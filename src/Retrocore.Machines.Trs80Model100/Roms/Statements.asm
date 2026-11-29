;; MODEL 100 ROM: DEF, THE LINE-NUMBER SCANNER, RUN, GOSUB, GOTO, RETURN, DATA, LET, ON, RESUME, ERROR, IF, PRINT,
;; LINE INPUT, INPUT AND READ
;;
;; Microsoft's control and input-output statements, in MBASIC's order and mostly its code (Mbasic/Statements.asm and
;; PrintInput.asm), with the Model 100's own: DEF sets types only (DEFINT, DEFSNG, DEFDBL and DEFSTR are DEF and the
;; rest of the word), ON also sets ON COM (and ON MDM, the same trap), ON KEY and ON TIME$ traps, a trap's GOSUB is
;; made by TRPGOS, and PRINT has PRINT @. In order:
;;
;; - ST_DEF and DEFCON set DEFTBL's types; INTIDX and FCERR; LINSPC and LINGET read line numbers.
;; - RUN, GOSUB, GOTO and RETURN. A GOSUB's stack entry is 7 bytes: the GOSUB token, a word that is zero for a
;;   GOSUB and a trap's entry for a trap's (TRPGOS), the line and the text pointer.
;; - DATA and REM skip text; LET assigns, copying a string into string space where it must.
;; - ON ERROR GOTO, the traps' ON ... GOSUB, and ON n GOTO and GOSUB; RESUME and ERROR; IF.
;; - PRINT and LPRINT, with their print zones and TAB(; FINPRT sends output back to the screen.
;; - LINE INPUT, INPUT and READ: INPUT and READ share the assignment of each value (LOPDAT to TRMOK), and LINE
;;   INPUT assigns through LETCN2.
;;
;; Runs at $0872-$0DA8. Model100.asm describes the ROM as a whole and how it is named.

;; DEF: sets the default type of letters, for DEFINT, DEFSNG, DEFDBL and DEFSTR.
;;
;; Remarks: The Model 100 has no DEF FN. CRUNCH has turned the INT of DEFINT into its token, so DEF sees the
;; token, or the letters SNG, DBL or STR.
;;
;; In:    A = the character after DEF, HL = the text at it
;; Errors: Syntax error for anything else
ST_DEF:
    CPI TK_INT
    JZ ST_DEF_1
    CPI 'D'
    JNZ ST_DEF_2
    RST 2                               ; CHRGTR
    RST 1
    .byte 'B'                           ; SYNCHR
    RST 1
    .byte 'L'                           ; SYNCHR
    MVI E,$08                           ; DEFDBL: double precision
    JMP DEFCON

ST_DEF_1:
    RST 2                               ; CHRGTR
    MVI E,$02                           ; DEFINT: integer
    JMP DEFCON

ST_DEF_2:
    RST 1
    .byte 'S'                           ; SYNCHR
    CPI 'N'
    JNZ ST_DEF_3
    RST 2                               ; CHRGTR
    RST 1
    .byte 'G'                           ; SYNCHR
    MVI E,$04                           ; DEFSNG: single precision
    JMP DEFCON

ST_DEF_3:
    RST 1
    .byte 'T'                           ; SYNCHR
    RST 1
    .byte 'R'                           ; SYNCHR
    MVI E,$03                           ; DEFSTR: string

;; Sets the default type of each letter or letter range in the list to the type code in E.
;;
;; In:    E = the type code (2 integer, 3 string, 4 single, 8 double), HL = the text, at the first letter
;; Errors: Syntax error
DEFCON:
    CALL L_40F1                         ; ISLET: carry when not a letter
    LXI B,SNERR                         ; the return for an error
    PUSH B
    RC                                  ; a letter must start the range
    SUI 'A'                             ; C = the first letter as an index from A
    MOV C,A
    MOV B,A                             ; B = the last letter, the same for one letter
    RST 2                               ; CHRGTR
    CPI TK_MINUS
    JNZ NOTRNG
    RST 2                               ; CHRGTR
    CALL L_40F1                         ; ISLET: a letter must end the range
    RC
    SUI 'A'                             ; B = the last letter as an index
    MOV B,A
    RST 2                               ; CHRGTR

;; Stores the type code in E for the letters from C to B in DEFTBL.
NOTRNG:
    MOV A,B
    SUB C
    RC                                  ; a backward range is a syntax error
    INR A                               ; A = how many letters to set
    XTHL                                ; drop the error return, keep the text pointer
    LXI H,DEFTBL
    MVI B,$00                           ; BC = the first letter's index
    DAD B

;; Stores E in A entries of DEFTBL, then moves on to the next letter range after a comma.
LPDCHG:
    MOV M,E
    INX H
    DCR A
    JNZ LPDCHG
    POP H                               ; HL = the text
    MOV A,M
    CPI ','                             ; a comma brings another range
    RNZ
    RST 2                               ; CHRGTR
    JMP DEFCON

;; Gets the next character and evaluates a non-negative integer into DE, else an Illegal function call.
;;
;; In:    HL = the text, just before the expression
;; Out:   DE = the integer, HL = the text after it
;; Errors: Illegal function call, and the expression's errors
INTIDX:
    RST 2                               ; CHRGTR

;; Evaluates a non-negative integer expression into DE, else an Illegal function call.
;;
;; In:    HL = the text, at the expression
;; Out:   DE = the integer, HL = the text after it
;; Errors: Illegal function call, and the expression's errors
INTID2:
    CALL GETIN2                         ; DE = the integer, negative for a negative one
    RP

;; Reports an Illegal function call (?FC) through <ERROR>.
FCERR:
    MVI E,ERR_FC
    JMP ERROR

;; Reads a line number at HL into DE, accepting a period for the current line (DOT).
;;
;; In:    HL = the text, at the line number
;; Out:   DE = the line number, HL = the text at the character after it, A = that character,
;;   zero = set for the end of the statement
LINSPC:
    MOV A,M
    CPI '.'                             ; a period means the current line
    XCHG
    LHLD DOT                            ; DE = the line last entered, listed or in error
    XCHG
    JZ CHRGTR                           ; skip the period

;; Reads a line number into DE.
;;
;; Remarks: A number is read digit by digit up to 65529; a digit that would take it further is left as the
;; terminator, with carry set, for the caller to give a syntax error.
;;
;; In:    HL = the text, at the line number
;; Out:   DE = the line number, HL = the text at the character after it, A = that character,
;;   zero = set for the end of the statement, carry = set when a digit was left
;; Entry: LINGT2 = starts at the character after HL
LINGET:
    DCX H

LINGT2:
    LXI D,$0000                         ; the number so far

;; Adds the next digit to the line number in DE.
MORLIN:
    RST 2                               ; CHRGTR
    RNC                                 ; not a digit: done
    PUSH H
    PUSH PSW                            ; keep the digit
    LXI H,$1998                         ; 6552: another digit could pass 65529
    RST 3                               ; COMPAR
    JC POPHSR                           ; too big: leave the digit for a syntax error
    MOV H,D
    MOV L,E
    DAD D                               ; HL = the number times 2
    DAD H                               ; times 4
    DAD D                               ; times 5
    DAD H                               ; times 10
    POP PSW
    SUI '0'                             ; the digit's value
    MOV E,A
    MVI D,$00
    DAD D
    XCHG                                ; DE = the new number
    POP H
    JMP MORLIN

;; Restores the digit's flags and the text pointer, ending the line number at the digit.
POPHSR:
    POP PSW
    POP H
    RET

;; RUN: runs the program from its start or from a line, or loads a file and runs it.
;;
;; In:    A = the character after RUN, zero = set for the end of the statement, carry = set for a digit,
;;   HL = the text at it
ST_RUN:
    JZ L_3F28                           ; no argument: clear and run from the start
    JNC L_4D6E                          ; a file name

;; Clears the variables and the stack, then goes to the line number at HL, returning to NEWSTT.
CONRUN:
    CALL L_3F2C                         ; clear, keeping HL
    LXI B,NEWSTT
    JMP RUNC2

;; GOSUB: stacks a GOSUB entry, then goes to the line.
;;
;; In:    HL = the text, at the line number
;; Errors: Syntax error, Undefined line, Out of memory
ST_GOSUB:
    MVI C,$03                           ; room for 6 bytes
    CALL GETSTK
    POP B                               ; BC = the return to NEWSTT
    PUSH H                              ; the text, to continue after RETURN
    PUSH H
    LHLD CURLIN
    XTHL                                ; stack the line of the GOSUB
    LXI B,$0000                         ; not a trap's
    PUSH B
    LXI B,NEWSTT
    MVI A,TK_GOSUB
    PUSH PSW
    INX SP                              ; only the token's byte

RUNC2:
    PUSH B                              ; the return, to NEWSTT

;; GOTO: goes to the line, searching from the next line when it is ahead and from the start when not.
;;
;; In:    HL = the text, at the line number
;; Errors: Undefined line
;; Entry: GOTOLN = goes to the line in DE
ST_GOTO:
    CALL LINGET

GOTOLN:
    CALL ST_REM                         ; HL = the end of the line, keeping DE
    INX H                               ; HL = the next line
    PUSH H
    LHLD CURLIN
    RST 3                               ; COMPAR: is the target after the current line?
    POP H
    CC LOOP                             ; ahead: search from the next line
    CNC FNDLIN                          ; behind, or not found: search from the start
    MOV H,B                             ; HL = the line, less one, for NEWSTT
    MOV L,C
    DCX H
    RC

;; Reports an Undefined line (?UL) through <ERROR>.
ULERR:
    MVI E,ERR_UL
    JMP ERROR

;; Makes the GOSUB of an ON COM (or MDM), ON KEY or ON TIME$ trap: stacks its entry with the trap's in place of
;; GOSUB's zero word, and runs the trap's line.
;;
;; Remarks: RETURN turns the trap back on from the word (L_3FC7).
;;
;; In:    HL = the text after the statement it interrupts, DE = the trap's line, BC = the trap's entry
TRPGOS:
    PUSH H
    PUSH H
    LHLD CURLIN
    XTHL                                ; stack the line it interrupted
    PUSH B                              ; the trap's entry
    MVI A,TK_GOSUB
    PUSH PSW
    INX SP                              ; only the token's byte
    XCHG
    DCX H
    SHLD SAVTXT
    INX H
    JMP GONE4                           ; run the trap's line

;; RETURN: pops the stack to the latest GOSUB entry and goes on after that GOSUB, or gives RETURN without GOSUB.
;;
;; Remarks: A trap's RETURN turns its trap back on (L_3FC7). D_FB97, which the ROM never sets (EDENT clears it),
;; would end a RETURN to direct mode at Ok.
;;
;; In:    zero = set for the end of the statement
;; Errors: RETURN without GOSUB
ST_RETURN:
    RNZ                                 ; RETURN takes no argument
    MVI D,$FF                           ; a variable no FOR entry matches
    CALL FNDFOR                         ; past all the FOR entries
    CPI TK_GOSUB
    JZ ST_RETURN_1
    DCX H

ST_RETURN_1:
    SPHL                                ; drop the FOR entries above it
    SHLD SAVSTK
    MVI E,ERR_RG
    JNZ ERROR
    POP H                               ; the trap's entry, or zero
    MOV A,H
    ORA L
    JZ ST_RETURN_2
    MOV A,M
    ANI $01
    CNZ L_3FC7                          ; turn the trap back on

ST_RETURN_2:
    POP H
    SHLD CURLIN                         ; the GOSUB's line
    INX H
    MOV A,H
    ORA L
    JNZ ST_RETURN_3
    LDA D_FB97
    ORA A
    JNZ STPRDY

ST_RETURN_3:
    LXI H,NEWSTT
    XTHL                                ; HL = the text at the GOSUB's line number
    .byte $3E                           ; MVI A,$E1: skips the next byte

;; Pops the text pointer and skips the rest of the statement (<ST_DATA>).
DATAPH:
    POP H

;; DATA: skips to the end of the statement, passing over quoted strings.
;;
;; Remarks: Inside a quoted string only the end of the line ends it. The IF tokens passed outside quotes are
;; counted in D, so a false IF can find its own ELSE (FALSIF).
;;
;; In:    HL = the text
;; Out:   HL = the text at the colon or zero, A = it, zero = set, D = D plus the IFs passed
;; Uses:  BC
;; Entry: ST_REM = skips to the end of the line
ST_DATA:
    .byte $01                           ; LXI B,$0E3A: C = the colon, B = $0E, and the next MVI's operand is a NOP
    .byte ':'

ST_REM:
    MVI C,$00                           ; only the end of the line
    MVI B,$00                           ; B = 0, the terminator inside quotes

;; Trades the terminators in B and C, at a quote.
EXCHQT:
    MOV A,C
    MOV C,B
    MOV B,A

REMER:
    MOV A,M
    ORA A
    RZ                                  ; the end of the line
    CMP B
    RZ                                  ; the terminator, unless in quotes
    INX H
    CPI '"'                             ; a quote trades the terminators
    JZ EXCHQT
    SUI TK_IF
    JNZ REMER
    CMP B                               ; carry for an IF outside quotes
    ADC D                               ; which counts it in D
    MOV D,A
    JMP REMER

;; Assigns the FAC to the variable on the stack, with the type less 3 pushed above it (<LETCN2>).
LETCON:
    POP PSW
    ADI $03
    JMP LETCN2

;; LET, and an assignment without it: assigns the value to the variable.
;;
;; In:    HL = the text, at the variable
;; Out:   DE = the variable's address for a number, HL = the text after the value
;; Errors: Syntax error, Type mismatch
ST_LET:
    CALL L_4790                         ; PTRGET: DE = the variable
    RST 1
    .byte TK_EQUAL                      ; SYNCHR
    XCHG
    SHLD TEMP                           ; for FOR
    XCHG
    PUSH D                              ; keep the variable's address
    LDA VALTYP                          ; the variable's type
    PUSH PSW
    CALL FRMEVL                         ; the value to assign
    POP PSW

;; Assigns the FAC to the variable whose address is on the stack, converting it to the type in A.
;;
;; Remarks: A string is copied into string space when its text is in the input buffer or above (BUFMIN on the
;; Model 100, $F683 on the Tandy 102), when its descriptor is DSCTMP or another variable's; a literal in the
;; program, and a temporary's string in string space, are used where they are.
;;
;; In:    A = the variable's type, HL = the text
;; Out:   DE = the variable's address for a number, HL = the text
;; Entry: INPCOM = with the variable's address in HL and the text on the stack, LETCN4 = with no conversion
LETCN2:
    XTHL                                ; HL = the variable, stack the text

INPCOM:
    MOV B,A
    LDA VALTYP                          ; the value's type
    CMP B
    MOV A,B
    JZ LETCN5                           ; the same: no conversion
    CALL DOCNVF                         ; convert to the variable's type

LETCN4:
    LDA VALTYP

LETCN5:
    LXI D,FAC                           ; where singles and doubles are
    CPI $02
    JNZ LETCN6
    LXI D,D_FC1A                        ; where integers are

LETCN6:
    PUSH H                              ; keep the variable's address
    CPI $03
    JNZ COPNUM                          ; numbers are copied straight in
    LHLD D_FC1A                         ; the string's descriptor
    PUSH H
    INX H
    MOV E,M                             ; DE = the string's text
    INX H
    MOV D,M

.if MODEL = 100
    LXI H,BUFMIN
.else
    LXI H,$F683
.endif

    RST 3                               ; COMPAR: in the input buffer or above?
    JC LETCN7                           ; copy it
    LHLD STREND
    RST 3                               ; COMPAR: in string space?
    POP D                               ; DE = the descriptor
    JNC DNTCPY                          ; a literal in the program is pointed at
    LXI H,DSCTMP-1
    RST 3                               ; COMPAR: DSCTMP?
    JC LETCN6_1                         ; copy it
    LXI H,TEMPST-1
    RST 3                               ; COMPAR: a temporary?
    JC DNTCPY                           ; its string is used where it is

LETCN6_1:
    .byte $3E                           ; MVI A,$D1: skips the next byte

LETCN7:
    POP D
    CALL FRETMS                         ; free the temporary
    XCHG
    CALL STRCPY                         ; copy the string

;; Frees the temporary descriptor and stores the string's descriptor in the variable.
DNTCPY:
    CALL FRETMS                         ; free the temporary, keeping its string
    XTHL                                ; HL = the variable

;; Copies the value or descriptor at DE into the variable at HL, and gets back the text pointer.
COPNUM:
    CALL L_3465                         ; VALTYP bytes from DE to HL
    POP D                               ; DE = a number's variable, for FOR
    POP H                               ; HL = the text
    RET

;; ON: ON ERROR GOTO sets or clears the error trap; ON COM (or MDM), ON KEY and ON TIME$ GOSUB set their traps' lines;
;; ON n GOTO and ON n GOSUB go to the nth line.
;;
;; In:    A = the character after ON, HL = the text at it
;; Errors: Syntax error, Undefined line
ST_ON:
    CPI TK_ERROR
    JNZ ONTRAP
    RST 2                               ; CHRGTR
    RST 1
    .byte TK_GOTO                       ; SYNCHR
    CALL LINGET                         ; DE = the trap line
    MOV A,D
    ORA E
    JZ RESTRP                           ; line 0 turns the trap off
    CALL FNDLN1                         ; BC = the line, carry when it exists
    MOV D,B                             ; DE = the line's address
    MOV E,C
    POP H                               ; HL = the text
    JNC ULERR                           ; no such line

;; Stores the error trap line; turning the trap off inside a trap routine reports the pending error.
RESTRP:
    XCHG
    SHLD ONELIN                         ; the trap line's address, zero for none
    XCHG
    RC                                  ; a trap set: done
    LDA ONEFLG                          ; in a trap routine?
    ORA A
    MOV A,E
    RZ                                  ; no: just turned off
    LDA ERRFLG                          ; the error being trapped is reported now
    MOV E,A
    JMP ERRESM

;; Sets the lines of ON COM GOSUB, ON KEY GOSUB and ON TIME$ GOSUB (ON MDM GOSUB is ON COM's): a list of lines, one
;; for each trap, a line 0 or a missing one leaving none.
;;
;; Remarks: L_1AFC reads COM, MDM (COM's trap), KEY or TIME$, with B = the first trap's number and C = how many
;; there are, or carry for none of them; L_1B22 stores trap A's line DE.
ONTRAP:
    CALL L_1AFC
    JC NTOERR                           ; not a trap: ON n
    PUSH B
    RST 2                               ; CHRGTR
    RST 1
    .byte TK_GOSUB                      ; SYNCHR
    XRA A                               ; A counts the lines

ONTRAP_1:
    POP B
    PUSH B
    CMP C
    JNC SNERR                           ; more lines than traps
    PUSH PSW
    CALL LINGET                         ; DE = the line, 0 if none
    MOV A,D
    ORA E
    JZ ONTRAP_2
    CALL FNDLN1                         ; DE = the line's address
    MOV D,B
    MOV E,C
    POP H
    JNC ULERR

ONTRAP_2:
    POP PSW
    POP B
    PUSH PSW
    ADD B                               ; A = the trap's number
    PUSH B
    CALL L_1B22                         ; its line
    DCX H
    RST 2                               ; CHRGTR
    POP B
    POP D
    RZ                                  ; the end of the list
    PUSH B
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    POP PSW
    INR A
    JMP ONTRAP_1

;; ON n GOTO and ON n GOSUB: goes to the nth line number, or on to the next statement if there is none.
NTOERR:
    CALL GETBYT                         ; E = n
    MOV A,M
    MOV B,A                             ; B = GOTO or GOSUB
    CPI TK_GOSUB
    JZ ISGOSU
    RST 1
    .byte TK_GOTO                       ; SYNCHR
    DCX H

ISGOSU:
    MOV C,E                             ; C counts down to the line number

LOOPON:
    DCR C
    MOV A,B                             ; the nth one: run the GOTO or GOSUB from here
    JZ GONE2
    CALL LINGT2                         ; skip a line number
    CPI ','
    RNZ                                 ; no more: go on after ON
    JMP LOOPON

;; RESUME: goes back to the error's statement (RESUME or RESUME 0), the statement after it (RESUME NEXT) or a line
;; (RESUME n), ending the error handler.
;;
;; Remarks: Outside a handler, RESUME also clears the ON ERROR GOTO line before RESUME without error.
;;
;; In:    HL = the text after RESUME
;; Errors: RESUME without error, Syntax error, Undefined line
ST_RESUME:
    LDA ONEFLG
    ORA A
    JNZ ST_RESUME_1
    STA ONELIN                          ; no ON ERROR GOTO
    STA ONELIN+1
    JMP RWERR

ST_RESUME_1:
    INR A                               ; ONEFLG was $FF: A = 0
    STA ERRFLG                          ; no error now
    MOV A,M
    CPI TK_NEXT
    JZ RESNXT
    CALL LINGET                         ; DE = the line, zero when none
    RNZ                                 ; anything more: syntax error
    MOV A,D
    ORA E
    JZ ST_RESUME_2
    CALL GOTOLN                         ; RESUME n
    XRA A
    STA ONEFLG
    RET

RESNXT:
    RST 2                               ; CHRGTR
    RNZ
    JMP RESTXT                          ; zero: skip the failing statement

ST_RESUME_2:
    XRA A
    STA ONEFLG
    INR A                               ; nonzero: retry the failing statement

;; Goes back to the line and statement of the error: retries it if nonzero, else skips it.
;;
;; Remarks: D_FB97, which the ROM never sets, would make a skipped direct statement end at STPEND.
;;
;; In:    zero = set to go on after the failing statement
RESTXT:
    LHLD ERRTXT
    XCHG                                ; DE = the text of the error
    LHLD ERRLIN
    SHLD CURLIN                         ; back in the line of the error
    XCHG                                ; HL = the text, DE = the line
    RNZ                                 ; retry: run the statement again
    MOV A,M
    ORA A                               ; at a line's start?
    JNZ NOTBGL
    INX H                               ; skip the link and line number
    INX H
    INX H
    INX H

;; Steps to the failing statement's start, then skips it.
NOTBGL:
    INX H
    MOV A,D
    ANA E
    INR A                               ; zero in direct mode
    JNZ NOTBGL_1
    LDA D_FB97
    DCR A
    JZ STPEND

NOTBGL_1:
    XRA A
    STA ONEFLG
    JMP ST_DATA

;; ERROR: makes the error with the given code happen.
;;
;; In:    HL = the text, at the code
;; Errors: the given code, Illegal function call for 0, Syntax error
ST_ERROR:
    CALL GETBYT                         ; A = E = the code
    RNZ                                 ; anything more: syntax error
    ORA A
    JZ FCERR                            ; code 0 is an Illegal function call
    JMP ERROR

;; IF: evaluates the condition and runs the THEN part if it is true, else the matching ELSE part.
;;
;; Remarks: The THEN part is a line number, a statement, or GOTO and a line number (IF ... GOTO).
;;
;; In:    HL = the text, at the condition
;; Errors: Syntax error, and the expression's errors
ST_IF:
    CALL FRMEVL                         ; the condition
    MOV A,M
    CPI ','                             ; a comma may come before THEN
    CZ CHRGTR
    CPI TK_GOTO
    JZ OKGOTO
    RST 1
    .byte TK_THEN                       ; SYNCHR
    DCX H

;; Tests the condition in the FAC, running the THEN part if it is true and looking for an ELSE if not.
OKGOTO:
    PUSH H
    CALL L_3411                         ; zero when false
    POP H
    JZ FALSIF

;; Runs the THEN or ELSE part: goes to a line number, or runs the statement.
DOCOND:
    RST 2                               ; CHRGTR
    JC ST_GOTO
    JMP GONE3

;; Skips a false IF's THEN part to its matching ELSE, counting nested IFs, or to the end of the line.
FALSIF:
    MVI D,$01                           ; one ELSE to find

SKPMRF:
    CALL ST_DATA                        ; skip a statement, counting IFs in D
    ORA A
    RZ                                  ; the line ended with no ELSE
    RST 2                               ; CHRGTR
    CPI TK_ELSE
    JNZ SKPMRF
    DCR D                               ; a nested IF's ELSE: keep looking
    JNZ SKPMRF
    JMP DOCOND                          ; the matching ELSE: run what follows it

;; LPRINT: PRINT to the printer.
;;
;; In:    HL = the text after LPRINT, A = its first character
;; Out:   HL = the end of the statement
ST_LPRINT:
    MVI A,$01                           ; 1 = the printer
    STA PRTFLG
    JMP NEWCHR

;; PRINT: picks the file for PRINT # and the screen position for PRINT @, then prints each item of the list.
;;
;; Remarks: Items are separated by commas, which move to the next 14-column zone, or by semicolons, which print
;; nothing. A number is printed with a space after it, on a new line if it would not fit on this one; a string
;; is printed as it is. A list that does not end in a comma or semicolon ends with a new line. PRINT USING is
;; L_4991's.
;;
;; In:    HL = the text after PRINT, A = its first character
;; Out:   HL = the end of the statement
;; Entry: NEWCHR = takes the next item, the text pointer at the character before it,
;;   PRINTC = takes the item at HL, A and the flags from CHRGTR
ST_PRINT:
    MVI C,$02                           ; the mode PRINT # needs: output
    CALL FILGET                         ; PRINT #n, sets the file to print to
    CPI '@'
    CZ L_1D5F                           ; PRINT @: moves the cursor

NEWCHR:
    DCX H                               ; fetch the character again
    RST 2                               ; CHRGTR
    CZ L_4BCB                           ; CRDO: the statement's end, without ; or , ends the line

PRINTC:
    JZ FINPRT                           ; the statement ended
    CPI TK_USING
    JZ L_4991                           ; PRINT USING
    CPI TK_TAB
    JZ TABER
    PUSH H                              ; keep the text pointer
    CPI ','                             ; a comma moves to the next print zone
    JZ COMPRT
    CPI ';'                             ; a semicolon prints nothing
    JZ NOTABR
    POP B                               ; drop the text pointer
    CALL FRMEVL                         ; evaluate the item
    PUSH H
    RST 5                               ; GETYPE
    JZ PRINTS                           ; a string is printed as it is
    CALL L_39E8                         ; FOUT: a number becomes its text,
    CALL STRLIT                         ; a temporary string
    MVI M,' '                           ; with a space after it:
    LHLD D_FC1A                         ; HL = its descriptor
    INR M                               ; one character longer

;; Prints the number's string in the FAC, first starting a new line if it would not fit on this one.
;;
;; Remarks: A file, and a console width of 255, never start a new line; the printer's line is 255 columns.
;;
;; In:    D_FC1A = the string's descriptor, the text pointer on the stack
STRDON:
    CALL L_421A                         ; a file has no line length to check
    JNZ LINCH2
    LHLD D_FC1A                         ; HL = the descriptor, its length first
    LDA PRTFLG
    ORA A
    JZ ISTTY                            ; zero: the console
    LDA LPTPOS                          ; the printer's column
    ADD M
    CPI $FF
    JMP LINCHK

;; Starts a new console line if the item at HL would not fit on the current one, then prints it.
;;
;; In:    HL = the string's descriptor, the text pointer on the stack
ISTTY:
    LDA LINLEN                          ; B = the console's width
    MOV B,A
    INR A                               ; 255 is an endless line
    JZ LINCH2
    LDA TTYPOS                          ; the cursor's column
    ADD M
    DCR A
    CMP B

LINCHK:
    JC LINCH2                           ; it fits
    CZ L_4BD1                           ; just reaches the end
    CNZ L_4BCB                          ; CRDO: a new line

LINCH2:
    CALL STRPRT
    ORA A

PRINTS:
    CZ STRPRT                           ; a string
    POP H                               ; HL = the text pointer
    JMP NEWCHR

;; Moves PRINT's output to the next 14-column print zone, for a comma.
;;
;; Remarks: The console and the printer start a new line instead from their last zone's column (CLMLST, and 238
;; for the printer); a file never does.
;;
;; In:    HL = the text at the comma, also on the stack
COMPRT:
    LXI B,$0008                         ; the column's offset in a file's block
    LHLD PTRFIL
    DAD B                               ; HL = the file's column
    CALL L_421A
    MOV A,M
    JNZ MORCOM                          ; a file: from its own column
    LDA PRTFLG
    ORA A
    JZ ISCTTY                           ; zero: the console
    LDA LPTPOS
    CPI $EE                             ; the printer's last zone
    JMP CHKCOM

;; Moves to the console's next print zone, or starts a new line from the last zone's column.
ISCTTY:
    LDA CLMLST                          ; B = the console's last zone
    MOV B,A
    LDA TTYPOS                          ; A = the cursor's column
    CMP B                               ; at or past the last zone: a new line

;; Starts a new line if carry is clear, else prints the spaces to the next 14-column zone.
;;
;; In:    carry = clear for a new line, A = the column, the text pointer on the stack
;; Entry: MORCOM = prints the spaces from the column in A
CHKCOM:
    CNC L_4BCB                          ; CRDO
    JNC NOTABR                          ; a new line is already a zone's start

MORCOM:
    SUI $0E                             ; the column within its zone
    JNC MORCOM
    CMA                                 ; A = the spaces to the next zone, less one
    JMP ASPA2

;; TAB(: prints spaces to the column given, counting from the file's, the printer's or the screen's column.
TABER:
    CALL GTBYTC                         ; E = the column
    RST 1
    .byte ')'                           ; SYNCHR
    DCX H
    PUSH H
    LXI B,$0008
    LHLD PTRFIL
    DAD B
    CALL L_421A
    MOV A,M                             ; a file's column
    JNZ DOSIZT
    LDA PRTFLG
    ORA A
    JZ TTYIST
    LDA LPTPOS                          ; the printer's
    JMP DOSIZT

;; Prints spaces from the cursor's column up to the column in E.
TTYIST:
    LDA TTYPOS                          ; or the console's

;; Prints the spaces from the column in A to the column in E, if E is to the right.
;;
;; In:    A = the current column, E = the column to tab to, the text pointer on the stack
DOSIZT:
    CMA                                 ; A = E - A - 1, carry when E is to the right
    ADD E
    JNC NOTABR

;; Prints A plus one spaces, then goes on to the next PRINT item.
;;
;; In:    A = the number of spaces, less one, the text pointer on the stack
;; Entry: NOTABR = prints nothing
ASPA2:
    INR A
    MOV B,A                             ; B counts the spaces
    MVI A,' '

REPOUT:
    RST 4                               ; OUTDO
    DCR B
    JNZ REPOUT

NOTABR:
    POP H                               ; HL = the text pointer
    RST 2                               ; CHRGTR: the next item or the end of the statement
    JMP PRINTC

;; Ends PRINT, INPUT or READ: sends output back to the screen.
;;
;; In:    HL = the text pointer
;; Out:   PRTFLG = 0, PTRFIL = 0, A = 0, HL kept
FINPRT:
    XRA A
    STA PRTFLG                          ; not the printer
    PUSH H
    MOV H,A
    MOV L,A
    SHLD PTRFIL                         ; nor a file
    POP H
    RET

;; LINE: LINE INPUT, LINE INPUT # (L_4F5B) and the graphics LINE (L_1C6D).
;;
;; Remarks: LINE INPUT reads the whole line typed into a string variable, after an optional quoted prompt and
;; with no question mark.
;;
;; In:    A = the character after LINE, HL = the text at it
;; Errors: Illegal direct, Type mismatch, and BREAK stops the program (STPEND)
ST_LINE:
    CPI TK_INPUT
    JNZ L_1C6D                          ; the graphics LINE
    RST 2                               ; CHRGTR
    CPI '#'
    JZ L_4F5B                           ; LINE INPUT #
    CALL ERRDIR                         ; not in direct mode
    MOV A,M
    CALL QTINP                          ; print a quoted prompt
    CALL L_4790                         ; PTRGET: DE = the variable
    CALL L_35D9                         ; CHKSTR: which must be a string
    PUSH D
    PUSH H
    CALL INLIN                          ; read the line
    POP D                               ; DE = the text pointer
    POP B                               ; BC = the variable
    JC STPEND                           ; BREAK stops the program
    PUSH B
    PUSH D
    MVI B,$00                           ; the line ends only at its zero
    CALL STRLT3                         ; make it a temporary string
    POP H
    MVI A,$03                           ; a string
    JMP LETCN2                          ; assign it

;; "?Redo from start", for an INPUT reply of the wrong form.
TRYAGN:
    .byte "?Redo from start"
    .byte $0D, $0A, $00

;; Handles badly formed data: a syntax error at the DATA line for READ, or asks again for INPUT.
;;
;; Remarks: Returns to NEWSTT with HL = the INPUT statement, to run it again.
;;
;; In:    FLGINP = nonzero for READ
;; Errors: Syntax error, at the DATA line, for READ
;; Entry: RDOIN2 = asks again, dropping the variable list pointer
TRMNOK:
    LDA FLGINP                          ; READ or INPUT?
    ORA A
    JNZ DATSNE                          ; READ: the DATA is wrong

RDOIN2:
    POP B                               ; drop the variable list pointer
    LXI H,TRYAGN                        ; "?Redo from start"
    CALL STROUT
    LHLD SAVTXT                         ; back to the start of the INPUT statement
    RET

;; INPUT #: reads the values from a file.
;;
;; In:    HL = the text at the #
FILSTI:
    CALL FILINP                         ; the file, which must be open for input
    PUSH H
    LXI H,BUFMIN                        ; the comma before the buffer
    JMP INPCN3

;; INPUT: prints the prompt and "? ", reads the reply and assigns its values, asking for more with "??" when the
;; reply has too few.
;;
;; Remarks: An empty reply leaves the variables as they are.
;;
;; In:    HL = the text after INPUT
;; Errors: Illegal direct, Syntax error, and BREAK stops the program (STPEND)
ST_INPUT:
    CALL ERRDIR                         ; not in direct mode
    MOV A,M
    CPI '#'
    JZ FILSTI                           ; INPUT #
    CALL ERRDIR
    MOV A,M
    LXI B,NOTQTI                        ; read the reply after the prompt
    PUSH B

;; Prints the quoted prompt at HL, which must be followed by a semicolon, or returns at once if there is none.
;;
;; In:    HL = the text, A = the character there
;; Out:   HL = the text after the prompt
;; Errors: Syntax error if no semicolon follows the prompt
QTINP:
    CPI '"'                             ; a prompt?
    MVI A,$00
    RNZ
    CALL STRLTI                         ; the prompt string

;; Requires the semicolon after INPUT's prompt, then prints the prompt.
;;
;; In:    HL = the text after the prompt, FAC = the prompt string
;; Out:   HL = the text after the semicolon
;; Errors: Syntax error if it is not a semicolon
;; Entry: INPCMA = prints the prompt
NTICMA:
    RST 1
    .byte ';'                           ; SYNCHR

INPCMA:
    PUSH H
    CALL STRPRT                         ; print the prompt
    POP H
    RET

;; Prints "? ", reads the reply, and goes on to assign its values, or leaves the variables for an empty one.
;;
;; In:    HL = the variable list
NOTQTI:
    PUSH H                              ; keep the variable list pointer
    CALL L_463E                         ; QINLIN: "? " and the reply
    POP B
    JC STPEND                           ; BREAK
    INX H
    MOV A,M
    ORA A
    DCX H
    PUSH B
    JZ DATAPH                           ; an empty reply: the variables stay

;; Puts the comma before INPUT's data and starts the assignment shared with READ.
;;
;; In:    HL = the byte before the data, the variable list on the stack
INPCN3:
    MVI M,','
    JMP INPCON

;; READ: assigns values from the DATA statements, from where the last READ stopped.
;;
;; In:    HL = the text after READ, A = its first character
;; Out:   HL = the end of the statement, DATPTR = where the data stopped
;; Errors: Out of DATA if the DATA runs out, Syntax error at the DATA line for a badly formed value
;; Entry: INPCON = enters for INPUT, with HL at the data and the variable list on the stack
ST_READ:
    PUSH H                              ; keep the variable list pointer
    LHLD DATPTR                         ; HL = where the last READ stopped
    .byte $F6                           ; ORI $AF: skips the next byte, A nonzero for READ

INPCON:
    XRA A
    STA FLGINP                          ; zero for INPUT
    XTHL                                ; stack the data, HL = the variable list
    JMP LOPDAT

;; Requires the comma between variables, then assigns the next one.
;;
;; In:    HL = the variable list, the data pointer on the stack
;; Errors: Syntax error without the comma
;; Entry: LOPDAT = assigns the variable at HL
LOPDT2:
    RST 1
    .byte ','                           ; SYNCHR

LOPDAT:
    CALL L_4790                         ; PTRGET: DE = the variable to fill
    XTHL                                ; stack the list, HL = the data
    PUSH D
    MOV A,M
    CPI ','                             ; a comma: a value follows
    JZ DATBK
    LDA FLGINP                          ; else READ looks for the next DATA
    ORA A
    JNZ DATLOP
    MVI A,'?'                           ; and INPUT asks for more: "??"
    RST 4                               ; OUTDO
    CALL L_463E                         ; QINLIN
    POP D
    POP B
    JC STPEND                           ; BREAK
    INX H
    MOV A,M
    DCX H
    ORA A
    PUSH B
    JZ DATAPH                           ; an empty reply: the rest stay
    PUSH D

;; Reads the next value from the data at HL into the variable on the stack.
;;
;; Remarks: A file's values are read by FILIND. A string may be quoted; an unquoted one ends at a comma, and for
;; READ at a colon too.
DATBK:
    CALL L_421A                         ; a file has its own rules
    JNZ FILIND
    RST 5                               ; GETYPE: the variable's type
    PUSH PSW
    JNZ NUMINS                          ; a number
    RST 2                               ; CHRGTR
    MOV D,A                             ; a quoted string ends at its quote
    MOV B,A
    CPI '"'
    JZ NOWGET
    LDA FLGINP
    ORA A
    MOV D,A                             ; INPUT: a colon is part of the string
    JZ NCOLST
    MVI D,':'                           ; READ: a colon ends it

;; Sets the comma as an unquoted string's other terminator and makes the string.
NCOLST:
    MVI B,','
    DCX H                               ; include the first character

;; Makes a string from the data at HL, ending at the terminator in B or D, and assigns it.
NOWGET:
    CALL STRLT2                         ; make the string

;; Assigns the value in the FAC to the variable on the stack, through LET's code, then goes on at STRDN2.
;;
;; In:    HL = the data after the value, GETYPE's flags and the variable on the stack
DOASIG:
    POP PSW                             ; A = the type less 3
    ADI $03
    XCHG                                ; DE = the data
    LXI H,STRDN2                        ; return there,
    XTHL                                ; HL = the variable
    PUSH D
    JMP INPCOM                          ; assign it

;; Converts the number in the data at HL into the FAC, then assigns it (<DOASIG>).
NUMINS:
    RST 2                               ; CHRGTR: past the byte before it and any blanks
    LXI B,DOASIG
    PUSH B
    JMP L_3840                          ; FIN

;; Checks that a value read ended at a comma or at the end of the data, then goes on to the next variable.
;;
;; Remarks: At the end of the list, READ keeps the data pointer in DATPTR, and INPUT prints "?Extra ignored" if
;; the reply had more.
;;
;; In:    HL = the data after the value, the variable list on the stack
;; Entry: TRMOK = goes on to the next variable
STRDN2:
    DCX H
    RST 2                               ; CHRGTR
    JZ TRMOK                            ; the data ended
    CPI ','                             ; or a comma follows
    JNZ TRMNOK

TRMOK:
    XTHL                                ; stack the data, HL = the list
    DCX H
    RST 2                               ; CHRGTR
    JNZ LOPDT2                          ; another variable follows
    POP D                               ; DE = the data
    LDA FLGINP
    ORA A
    XCHG                                ; HL = the data, DE = the text
    JNZ L_4095                          ; READ: keep the data pointer
    PUSH D                              ; INPUT
    CALL L_421A
    JNZ TRMOK_1                         ; a file's extra data is left
    MOV A,M
    ORA A
    LXI H,EXTIGN
    CNZ STROUT                          ; more data than variables

TRMOK_1:
    POP H
    JMP FINPRT

;; "?Extra ignored", when an INPUT reply has more values than variables.
EXTIGN:
    .byte "?Extra ignored", $0D, $0A
    .byte $00

;; Skips to the next DATA statement for READ, keeping each line's number in DATLIN for errors.
;;
;; In:    HL = the text, the variable and the data list on the stack
;; Errors: Out of DATA at the end of the program
;; Entry: NOWLIN = checks the statement at HL
DATLOP:
    CALL ST_DATA                        ; skip the statement
    ORA A                               ; zero: the line ended
    JNZ NOWLIN
    INX H                               ; the link to the next line
    MOV A,M
    INX H
    ORA M                               ; zero: the end of the program
    MVI E,ERR_OD
    JZ ERROR
    INX H
    MOV E,M                             ; DE = the line's number
    INX H
    MOV D,M
    XCHG
    SHLD DATLIN
    XCHG

NOWLIN:
    RST 2                               ; CHRGTR: the statement's token
    CPI TK_DATA
    JNZ DATLOP
    JMP DATBK

;; Requires an equals sign, then evaluates the expression after it.
FRMEQL:
    RST 1
    .byte TK_EQUAL                      ; SYNCHR
    JMP FRMEVL
