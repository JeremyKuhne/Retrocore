;; MODEL 100 ROM: DIM, THE VARIABLE SEARCH AND PRINT USING
;;
;; Microsoft's DIM, PTRGET and PRINT USING, in MBASIC's order and mostly its code (Mbasic/Variables.asm and
;; Console.asm), with names of two characters, as Level II's are, and no ERASE statement or user functions:
;;
;; - ST_DIM and PTRGET: PTRGET reads a name and its type, then finds the simple variable (NOARYS to SMKVAR) or the
;;   array element (ISARY to FINNOW), making either when it isn't there. PTRGTN is VARPTR's lookup, which makes no
;;   simple variable.
;; - PRINUS, PRINT USING: the format's fields are \...\ and ! for strings, and # with + - . , $$ ** and ^^^^ for
;;   numbers.
;;
;; Runs at $478B-$4B43. Model100.asm describes the ROM as a whole and how it is named.

;; DIM: makes each array in the list, with the sizes given.
;;
;; Remarks: Returns to DIMCON after each array, which goes on at a comma and returns at the end of the statement.
;; The ORI's operand skips PTRGET's XRA, so DIMFLG is set.
;;
;; In:    HL = the text after DIM
;; Errors: Syntax error for a bad name, Redimensioned array for an array that exists, Illegal function call for a
;;   negative size, Subscript out of range for an array too big, Out of memory
ST_DIM:
    LXI B,DIMCON                        ; back to DIMCON after each array
    PUSH B
    .byte $F6                           ; ORI $AF: A = nonzero for DIMFLG, skipping the XRA

;; Finds the variable or array element named at HL, making it if it does not exist.
;;
;; Remarks: A name is a letter and an optional letter or digit; more letters and digits are skipped, so only two
;; count. A type character (% $ ! #) gives the type, and otherwise DEFTBL does, by the first letter. A simple
;; variable's entry is its type (the value's size), its first and second characters, and its value; the simple
;; variables run from VARTAB to ARYTAB and the arrays from ARYTAB to STREND. Evaluating a subscript can call
;; PTRGET again, so what it keeps is on the stack.
;;
;; In:    HL = the text, at the name
;; Out:   DE = the value's address, HL = the text after the name and any subscripts, VALTYP = the type: 2 integer,
;;   3 string, 4 single, 8 double
;; Errors: Syntax error for a name that doesn't start with a letter or a bad subscript list, Illegal function call
;;   for a negative subscript, Subscript out of range, Redimensioned array (for DIM), Out of memory, and the
;;   subscripts' errors
PTRGET:
    XRA A                               ; not DIM
    STA DIMFLG
    MOV C,M                             ; C = the first character
    CALL ISLET                          ; it must be a letter
    JC SNERR
    XRA A
    MOV B,A                             ; B = the second character, none yet
    RST 2                               ; CHRGTR: carry for a digit
    JC ISSEC
    CALL ISLET2                         ; a letter?
    JC NOSEC                            ; neither: a one-character name

;; Keeps the name's second character and skips the rest of the name.
ISSEC:
    MOV B,A                             ; B = the second character

EATEM:
    RST 2                               ; skip the rest of the name
    JC EATEM
    CALL ISLET2
    JNC EATEM

;; Takes the type from the type character after the name, returning into HAVTYP with it in D, or from DEFTBL.
;;
;; In:    A = the character after the name, C = the first character, HL = the text there
NOSEC:
    CPI '%'+1                           ; a type character?
    JNC TABTYP
    LXI D,HAVTYP                        ; each match returns to HAVTYP with the type in D
    PUSH D
    MVI D,$02                           ; % integer
    CPI '%'
    RZ
    INR D                               ; $ string
    CPI '$'
    RZ
    INR D                               ; ! single
    CPI '!'
    RZ
    MVI D,$08                           ; # double
    CPI '#'
    RZ
    POP PSW                             ; none of them

;; Takes the type DEFINT, DEFSNG, DEFDBL and DEFSTR gave the name's first letter.
TABTYP:
    MOV A,C
    ANI $7F                             ; without bit 7
    MOV E,A
    MVI D,$00
    PUSH H
    LXI H,DEFTBL-'A'
    DAD D
    MOV D,M                             ; D = the type
    POP H
    DCX H                               ; no type character to pass

;; Records the type, then looks up an array when ( or [ follows the name, or a simple variable.
;;
;; Remarks: SUBFLG, nonzero, asks for a simple variable only: FOR sets it. The ROM never sets it to 1, MBASIC's
;; value for ERASE, so the jump to ERSFIN is never taken.
HAVTYP:
    MOV A,D
    STA VALTYP
    RST 2                               ; CHRGTR: past the name
    LDA SUBFLG
    DCR A
    JZ ERSFIN                           ; SUBFLG = 1: never on the Model 100
    JP NOARYS                           ; SUBFLG above 1: no arrays
    MOV A,M
    SUI '('                             ; ( or [ starts the subscripts
    JZ ISARY
    SUI '['-'('
    JZ ISARY

;; Searches the simple variables for the name and type PTRGET has read, making the variable if it isn't there.
;;
;; In:    HL = the text after the name, C = the first character, B = the second, VALTYP = the type
;; Out:   DE = the value's address, HL = the text
;; Errors: Out of memory
NOARYS:
    XRA A                               ; allow arrays again
    STA SUBFLG
    PUSH H                              ; keep the text pointer
    LHLD VARTAB
    JMP LOPFND

;; Compares the entry at DE with the name and type.
LOPTOP:
    LDAX D                              ; the entry's type, which is its value's size
    MOV L,A
    INX D
    LDAX D                              ; the first character
    INX D
    CMP C
    JNZ NOTIT1
    LDA VALTYP                          ; the same type?
    CMP L
    JNZ NOTIT1
    LDAX D                              ; the second character
    CMP B
    JZ FINPTR                           ; found

;; Steps to the next entry, past the value whose size is in L.
NOTIT1:
    INX D                               ; HL = DE + 1 + the value's size: the next entry
    MVI H,$00
    DAD D

;; Goes on with the entry at HL, or makes the variable at ARYTAB, the table's end.
LOPFND:
    XCHG                                ; DE = the entry
    LDA ARYTAB                          ; at ARYTAB, the table's end?
    CMP E
    JNZ LOPTOP
    LDA ARYTAB+1
    CMP D
    JNZ LOPTOP
    JMP SMKVAR                          ; not found: make it

;; Looks a variable up as PTRGET does, but gives DE = 0 instead of making a simple variable, for VARPTR. An array
;; is still made.
;;
;; Remarks: SMKVAR tells this caller by its return address, PTRGTR.
;;
;; In:    HL = the text, at the name
;; Out:   DE = the value's address, or 0 with A = 0 if the simple variable does not exist, HL = the text after the
;;   name
PTRGTN:
    CALL PTRGET

PTRGTR:
    RET

;; Returns DE = 0 from PTRGET, for PTRGTN's missing variable.
;;
;; Out:   DE = 0, A = 0, HL = the text
VARNOT:
    MOV D,A                             ; A = 0
    MOV E,A
    POP B                               ; drop the table's end
    XTHL                                ; the return address back, HL = the text
    RET

;; Makes a new simple variable at the variables' end, moving the arrays up, and zeroes it.
;;
;; Remarks: Called from PTRGTN, it returns DE = 0 instead (VARNOT); from RETVAR in the evaluator, which reads a
;; variable's value, it gives zero, or an empty string, without making the variable (FINZER).
;;
;; In:    DE = the table's end; on the stack, the text, then the return address
;; Out:   DE = the value's address, HL = the text
;; Errors: Out of memory
SMKVAR:
    POP H                               ; HL = the text
    XTHL                                ; HL = the return address, the text stacked
    PUSH D
    LXI D,PTRGTR                        ; from PTRGTN?
    RST 3
    JZ VARNOT
    LXI D,RETVAR                        ; from the evaluator?
    RST 3
    POP D
    JZ FINZER
    XTHL                                ; the return address back, HL = the text
    PUSH H
    PUSH B                              ; keep the name
    LDA VALTYP
    MOV C,A
    PUSH B                              ; C = the type, the value's size, kept
    MVI B,$00
    INX B                               ; and the type and two characters
    INX B
    INX B
    LHLD STREND
    PUSH H
    DAD B                               ; HL = the new STREND
    POP B
    PUSH H
    CALL BLTU                           ; move the arrays up
    POP H
    SHLD STREND
    MOV H,B                             ; HL = the arrays' new start
    MOV L,C
    SHLD ARYTAB

ZEROER:
    DCX H                               ; zero the entry, down to DE
    MVI M,$00
    RST 3
    JNZ ZEROER
    POP D                               ; E = the type
    MOV M,E
    INX H
    POP D                               ; the name: E the first character, D the second
    MOV M,E
    INX H
    MOV M,D
    XCHG

;; Returns the address of the value, just after the name, in DE.
;;
;; In:    DE = the entry's second character; the text on the stack
;; Out:   DE = the value's address, HL = the text
FINPTR:
    INX D                               ; DE = the value
    POP H                               ; HL = the text
    RET

;; Reads a missing variable as zero, or as an empty string, and returns past the evaluator's RETVAR without
;; making the variable.
;;
;; In:    A = 0; the text on the stack
;; Out:   FAC = zero, D_FC1A = zero or an empty string's descriptor, HL = the text
FINZER:
    STA FAC                             ; a zero exponent is zero
    MOV H,A
    MOV L,A
    SHLD D_FC1A
    RST 5                               ; GETYPE: a string?
    JNZ POPHR2
    LXI H,REDDY-1                       ; a zero byte: an empty string
    SHLD D_FC1A

POPHR2:
    POP H                               ; HL = the text
    RET

;; Evaluates an array reference's subscripts onto the stack, then looks the array up.
;;
;; Remarks: DIMFLG and VALTYP are kept on the stack while each subscript is evaluated, since a subscript can use
;; PTRGET too.
;;
;; In:    HL = the text, at the ( or [, A = 0, C = the first character, B = the second
;; Out:   DE = the element's address, HL = the text after the subscripts
;; Errors: Syntax error for a bad subscript list, Illegal function call for a negative subscript, Subscript out of
;;   range, Redimensioned array, Out of memory
ISARY:
    PUSH H
    LHLD DIMFLG                         ; DIMFLG and VALTYP, kept for recursion
    XTHL
    MOV D,A                             ; D = the subscripts so far

INDLOP:
    PUSH D
    PUSH B                              ; keep the name
    CALL INTIDX                         ; DE = the subscript
    POP B
    POP PSW                             ; A = the count
    XCHG
    XTHL                                ; the subscript under DIMFLG and VALTYP
    PUSH H
    XCHG
    INR A                               ; one more
    MOV D,A
    MOV A,M
    CPI ','                             ; another subscript
    JZ INDLOP
    CPI ')'
    JZ DOCHRT
    CPI ']'
    JNZ SNERR

;; Puts DIMFLG and VALTYP back and searches the arrays, with the subscript count on the stack.
DOCHRT:
    RST 2                               ; CHRGTR: past the ) or ]
    SHLD TEMP2                          ; the text after the subscripts
    POP H
    SHLD DIMFLG                         ; DIMFLG and VALTYP back
    MVI E,$00                           ; zero clear in the flags: subscripts
    PUSH D
    .byte $11                           ; LXI D,$F5E5: skips the next two bytes

;; MBASIC's entry for ERASE, which finds an array without subscripts. Nothing reaches it on the Model 100.
ERSFIN:
    PUSH H
    PUSH PSW                            ; zero set: no subscripts
    LHLD ARYTAB
    .byte $3E                           ; MVI A,$19: skips the DAD

;; Searches the arrays, ARYTAB to STREND, for the one named, then makes it or finds the element.
;;
;; Remarks: An array's entry is its type, its first and second characters, its size (the rest of the entry), its
;; number of dimensions, each dimension's size, and the elements. A match with DIMFLG set is Redimensioned array;
;; a different number of subscripts is Subscript out of range. The jumps for ERASE, on zero, are never taken.
;;
;; In:    HL = the array, DE = the size of the one before; on the stack, the subscript count, then the subscripts
LOPFDA:
    DAD D                               ; past the array before
    XCHG
    LHLD STREND
    XCHG                                ; DE = STREND
    RST 3                               ; COMPAR: the end?
    JZ NOTFDD
    MOV E,M                             ; E = the type
    INX H
    MOV A,M                             ; the first character
    INX H
    CMP C
    JNZ NMARY1
    LDA VALTYP
    CMP E
    JNZ NMARY1
    MOV A,M                             ; the second character
    CMP B

;; Loads the array's size into DE; goes on with the next array unless this one matched.
NMARY1:
    INX H                               ; HL = the size
    MOV E,M
    INX H
    MOV D,M
    INX H
    JNZ LOPFDA                          ; not this one
    LDA DIMFLG                          ; DIM of an array that exists
    ORA A
    JNZ DDERR
    POP PSW                             ; A = the subscript count
    MOV B,H                             ; BC = the dimension count's address
    MOV C,L
    JZ POPHRT                           ; ERASE: never on the Model 100
    SUB M                               ; the same number of dimensions?
    JZ GETDEF

;; Reports Subscript out of range through <ERROR>.
BSERR:
    LXI D,ERR_BS
    JMP ERROR

;; Makes a new array at the arrays' end, zeroes it, and finds the element unless DIM is making it.
;;
;; Remarks: Each dimension's size is its subscript plus one if DIM gave it, otherwise 11.
;;
;; In:    HL = STREND, C = the first character, B = the second; on the stack, the subscript count, then the
;;   subscripts
;; Out:   DE = the element's address, unless DIM is making the array, HL = the text
;; Errors: Subscript out of range for an array too big, Out of memory
NOTFDD:
    LDA VALTYP                          ; the type
    MOV M,A
    INX H
    MOV E,A                             ; DE = an element's size
    MVI D,$00
    POP PSW                             ; A = the subscript count
    JZ FCERR                            ; ERASE of a missing array: never on the Model 100
    MOV M,C                             ; the name
    INX H
    MOV M,B
    INX H
    MOV C,A                             ; C = the number of dimensions
    CALL GETSTK                         ; room for 2*C bytes above STREND
    INX H                               ; skip the size, stored last
    INX H
    SHLD TEMP3                          ; where the dimension count goes
    MOV M,C
    INX H
    LDA DIMFLG                          ; carry = set for DIM
    RAL
    MOV A,C

;; Stores each dimension's size, multiplying the array's size by it.
LOPPTA:
    LXI B,11                            ; 11 elements, 0 to 10
    JNC NOTDIM
    POP B                               ; BC = DIM's subscript
    INX B                               ; plus element zero

NOTDIM:
    MOV M,C                             ; this dimension's size
    PUSH PSW
    INX H
    MOV M,B
    INX H
    CALL UMULT                          ; DE = the size so far
    POP PSW
    DCR A
    JNZ LOPPTA
    PUSH PSW                            ; keep the DIM carry
    MOV B,D                             ; BC = the elements' size
    MOV C,E
    XCHG                                ; DE = the first element
    DAD D                               ; HL = the end
    JC OMERR
    CALL REASON                         ; room for it?
    SHLD STREND

;; Zeroes the elements, then stores the array's size, with its dimension count and dimensions.
ZERITA:
    DCX H                               ; zero the elements
    MVI M,$00
    RST 3
    JNZ ZERITA
    INX B                               ; the size, with the dimension count
    MOV D,A                             ; D = 0
    LHLD TEMP3
    MOV E,M                             ; E = the number of dimensions
    XCHG
    DAD H                               ; two bytes for each
    DAD B
    XCHG                                ; DE = the array's size
    DCX H
    DCX H
    MOV M,E                             ; store it
    INX H
    MOV M,D
    INX H                               ; HL = the dimension count
    POP PSW
    JC FINNOW                           ; DIM only makes the array

;; Works out the address of the element the stacked subscripts give.
;;
;; Remarks: The offset is built a dimension at a time, then multiplied by the element's size: 2, 3, 4 or 8. Each
;; pass leaves the pointer to the next dimension's size on the stack (XTHL), so the last leaves the first element's
;; address, which DONMUL pops. Each
;; pass leaves the pointer to the next dimension's size on the stack (XTHL), so the last leaves the first element's
;; address, which DONMUL pops.
;;
;; In:    HL = the array's dimension count, A = 0; on the stack, the subscripts, then PTRGET's return
;; Out:   DE = the element's address, HL = the text after the subscripts, from TEMP2
;; Errors: Subscript out of range for a subscript too large
GETDEF:
    MOV B,A                             ; BC = the offset, 0
    MOV C,A
    MOV A,M                             ; A = the number of dimensions
    INX H
    .byte $16                           ; MVI D,$E1: skips the POP

INLPNM:
    POP H                               ; HL = the next dimension's size's address
    MOV E,M                             ; DE = it
    INX H
    MOV D,M
    INX H
    XTHL                                ; keep the pointer, HL = the subscript
    PUSH PSW
    RST 3                               ; COMPAR: below the size?
    JNC BSERR
    CALL UMULT                          ; DE = the offset times the size
    DAD D                               ; plus the subscript
    POP PSW
    DCR A
    MOV B,H                             ; BC = the offset
    MOV C,L
    JNZ INLPNM
    LDA VALTYP                          ; the element's size
    MOV B,H
    MOV C,L
    DAD H                               ; times 2
    SUI $04
    JC SMLVAL                           ; an integer or string
    DAD H                               ; times 4 for a single
    JZ DONMUL
    DAD H                               ; times 8 for a double

;; Multiplies by 3 for a string (even parity), leaving an integer's 2.
SMLVAL:
    ORA A
    JPO DONMUL
    DAD B                               ; times 3 for a string

DONMUL:
    POP B                               ; BC = the first element
    DAD B
    XCHG

;; Returns with HL = the text after the subscripts.
FINNOW:
    LHLD TEMP2                          ; the text after the subscripts
    RET

;; Runs the USING part of PRINT, printing the values that follow by the format string.
;;
;; Remarks: The format is scanned for fields; text between them is printed as it is. Each field's description is
;; built in registers: D = the flags ($80 formatted, $40 commas, $20 asterisk fill, $10 dollar sign, $08 a + sign,
;; $04 a trailing sign, $01 exponential form), E = the digits before the point and C = those after it, with the
;; point, B = the format characters left. The stack holds the format's descriptor, whether values remain, and the
;; text pointer. FLGINP, Microsoft's USFLG, is whether a pass over the format printed a value. The fields are
;; MBASIC's but for & and the underline, which the Model 100 lacks. On the Tandy 102, L_7304 also copies a format
;; descriptor below $F5F0 to a temporary.
;;
;; In:    HL = the text after USING
;; Errors: Illegal function call for an empty format, a format without fields, or a field over 24 positions; Syntax
;;   error for a bad separator; Type mismatch for a format or string field's value that is not a string
PRINUS:
    CALL FRMCHK                         ; the format string

.if MODEL = 100
    CALL CHKSTR                         ; it must be a string
.else
    CALL L_7304                         ; CHKSTR, and a descriptor below $F5F0 copied to a temporary
.endif

    RST 1
    .byte ';'                           ; SYNCHR
    XCHG                                ; DE = the text pointer
    LHLD D_FC1A                         ; HL = the format's descriptor
    JMP INIUS

;; Starts another pass over the format string for the values left, unless the last pass printed none.
REUSST:
    LDA FLGINP                          ; was a value printed in the last pass?
    ORA A
    JZ FCERR3                           ; a format with no fields can't print values
    POP D                               ; DE = the format's descriptor
    XCHG                                ; HL = the descriptor, DE = the text pointer

;; Starts a pass over the format at the descriptor in HL, with the text pointer in DE.
INIUS:
    PUSH H                              ; keep the format's descriptor
    XRA A
    STA FLGINP                          ; no value printed in this pass yet
    INR A                               ; zero clear: values remain
    PUSH PSW
    PUSH D                              ; keep the text pointer
    MOV B,M                             ; B = the format's length
    INR B
    DCR B

FCERR3:
    JZ FCERR                            ; an empty format
    INX H                               ; HL = the format's text
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    JMP PRCCHR

;; Scans a \...\ string field after its opening backslash, its width the backslashes and the spaces between.
;;
;; In:    HL = the format after the backslash, B = the characters left
BGSTRF:
    MOV E,B                             ; E = the characters left, in case no field forms
    PUSH H                              ; keep the position after the backslash
    MVI C,$02                           ; a \ \ field is at least two wide

LPSTRF:
    MOV A,M
    INX H
    CPI $5C                             ; a closing backslash ends the field
    JZ ISSTRF
    CPI ' '                             ; only spaces may come between
    JNZ NOSTRF
    INR C                               ; widen the field
    DCR B
    JNZ LPSTRF

;; Prints the backslash of an unfinished string field as text and goes on after it.
NOSTRF:
    POP H                               ; back to just after the backslash
    MOV B,E
    MVI A,$5C                           ; print the backslash as text

;; Prints the format character in A as text, after any pending +, then scans for the next field.
NEWUCH:
    CALL PLSPRT
    RST 4                               ; OUTDO

;; Scans the format string at HL for the next field, printing the text before it.
;;
;; In:    HL = the format, B = the characters left
PRCCHR:
    XRA A                               ; a new field: no flags or digits yet
    MOV E,A
    MOV D,A

PLSFIN:
    CALL PLSPRT
    MOV D,A                             ; D = the field's flags
    MOV A,M                             ; A = the next format character
    INX H
    CPI '!'                             ; ! is a one-character string field
    JZ SMSTRF
    CPI '#'                             ; # starts a numeric field
    JZ NUMNUM
    DCR B
    JZ REUSIN                           ; the format's last character
    CPI '+'                             ; + asks for a sign before the number
    MVI A,$08                           ; the leading sign flag
    JZ PLSFIN
    DCX H
    MOV A,M                             ; reread the character
    INX H
    CPI '.'                             ; a period may start a numeric field
    JZ DOTNUM
    CPI $5C                             ; a backslash may start a string field
    JZ BGSTRF
    CMP M                               ; the rest need a doubled character
    JNZ NEWUCH
    CPI '$'                             ; $$ is a floating dollar sign
    JZ DOLRNM
    CPI '*'                             ; ** fills leading spaces with asterisks
    JNZ NEWUCH
    INX H
    MOV A,B
    CPI $02                             ; room for a $ after the **?
    JC NOTSPC
    MOV A,M
    CPI '$'                             ; **$ adds a dollar sign too

;; Takes a ** field, with the asterisk fill flag, and a **$ field's dollar sign.
NOTSPC:
    MVI A,$20                           ; the asterisk fill flag
    JNZ SPCNUM                          ; a plain ** field
    DCR B                               ; count the $
    INR E                               ; which takes a digit position
    .byte $FE                           ; CPI $AF: skips the XRA

;; Takes a $$ field: the floating dollar sign.
DOLRNM:
    XRA A
    ADI $10                             ; the dollar sign flag
    INX H                               ; skip the doubled character

;; Counts the doubled characters as digits and merges the flags in A.
SPCNUM:
    INR E                               ; the doubled characters count as digits
    ADD D
    MOV D,A                             ; merged into the field's flags

;; Counts the digits before the point, and the commas' flag.
NUMNUM:
    INR E                               ; one more digit before the point
    MVI C,$00                           ; no digits after the point yet
    DCR B
    JZ ENDNUS                           ; the format ended within the field
    MOV A,M
    INX H
    CPI '.'                             ; a period starts the fraction's digits
    JZ AFTDOT
    CPI '#'                             ; another digit
    JZ NUMNUM
    CPI ','                             ; a comma asks for thousands separators
    JNZ FINNUM
    MOV A,D
    ORI $40                             ; the comma flag
    MOV D,A
    JMP NUMNUM

;; Starts a numeric field at a period in the format if a number sign follows it.
DOTNUM:
    MOV A,M
    CPI '#'                             ; a digit must follow the period
    MVI A,'.'
    JNZ NEWUCH                          ; otherwise print the period as text
    MVI C,$01                           ; C counts the point
    INX H

;; Counts the digits after the point.
AFTDOT:
    INR C                               ; the point, then each digit after it
    DCR B
    JZ ENDNUS                           ; the format ended within the field
    MOV A,M
    INX H
    CPI '#'                             ; more of the fraction's digits
    JZ AFTDOT

;; Checks a numeric field for the four carets that ask for exponential form.
;;
;; Remarks: Without them, it returns to NOTSCI, which puts the format pointer and the field back.
FINNUM:
    PUSH D                              ; keep the field's flags and digit count
    LXI D,NOTSCI                        ; return there to undo the lookahead
    PUSH D
    MOV D,H                             ; DE = the position to restore
    MOV E,L
    CPI '^'
    RNZ
    CMP M                               ; four in a row are needed
    RNZ
    INX H
    CMP M
    RNZ
    INX H
    CMP M
    RNZ
    INX H
    MOV A,B
    SUI $04
    RC                                  ; not enough format left for all four
    POP D                               ; drop the NOTSCI return
    POP D                               ; the field's flags back
    MOV B,A                             ; B = the characters left after the carets
    INR D                               ; the exponential flag
    INX H
    .byte $CA                           ; JZ $D1EB, never taken after INR D: skips NOTSCI

NOTSCI:
    XCHG                                ; HL = the position after the field
    POP D                               ; the field's flags and digits back

;; Finishes a numeric field: places its sign, a leading + or a trailing + or -, then prints the next value in
;; it.
ENDNUS:
    MOV A,D                             ; A = the field's flags
    DCX H                               ; back to the character after the field
    INR E                               ; a position for the sign
    ANI $08
    JNZ ENDNUM                          ; a leading + already gives the sign a place
    DCR E
    MOV A,B
    ORA A
    JZ ENDNUM                           ; the format's end: no trailing sign
    MOV A,M
    SUI '-'
    JZ SGNTRL                           ; a trailing - prints a minus after negatives
    CPI $FE                             ; '+' less '-': a trailing +
    JNZ ENDNUM
    MVI A,$08                           ; the trailing plus flag

SGNTRL:
    ADI $04                             ; the trailing sign flags: $04 minus, $0C plus
    ADD D
    MOV D,A
    DCR B                               ; the sign character is used

;; Evaluates the next value and prints it in the numeric field just scanned.
;;
;; Errors: Illegal function call for a field over 24 positions
ENDNUM:
    POP H                               ; HL = the text pointer
    POP PSW                             ; zero when no values remain
    JZ FLDFIN                           ; no value left: finish the statement
    PUSH B                              ; keep the digit counts and flags
    PUSH D
    CALL FRMEVL                         ; the value to print
    POP D
    POP B
    PUSH B
    PUSH H
    MOV B,E                             ; B = the digits before the point
    MOV A,B
    ADD C                               ; the digits in all
    CPI 25
    JNC FCERR                           ; more than 24
    MOV A,D
    ORI $80                             ; bit 7 asks PUFOUT for formatted output
    CALL PUFOUT                         ; the number as a string
    CALL STROUT

;; Reads the separator after a value, then works out the position in the format and goes on with the scan.
FNSTRF:
    POP H                               ; HL = the text pointer
    DCX H                               ; reread the character after the value
    RST 2                               ; CHRGTR
    STC                                 ; carry asks for a new line at the end
    JZ CRDNUS                           ; the statement ends after this value
    STA FLGINP                          ; a value was printed in this pass
    CPI ';'                             ; a semicolon or comma may separate the values
    JZ SEMUSN
    CPI ','
    JNZ SNERR

SEMUSN:
    RST 2                               ; CHRGTR: past the separator

CRDNUS:
    POP B                               ; B = the format characters left
    XCHG                                ; DE = the text pointer
    POP H                               ; HL = the format's descriptor
    PUSH H                              ; kept for the next value
    PUSH PSW                            ; whether the statement ended
    PUSH D
    MOV A,M
    SUB B                               ; A = the format characters used
    INX H
    MVI D,$00
    MOV E,A
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    DAD D                               ; HL = the position after this field
    MOV A,B
    ORA A
    JNZ PRCCHR                          ; format remains: keep scanning
    JMP FINUSI                          ; the format is used up

;; Prints the format's last character as text and ends the pass, reusing the format if values remain.
REUSIN:
    CALL PLSPRT
    RST 4                               ; OUTDO

FINUSI:
    POP H                               ; HL = the text pointer
    POP PSW                             ; zero clear when values remain
    JNZ REUSST                          ; values remain: start the format over

;; Ends PRINT USING: a new line unless a separator ended the statement, then frees the format string.
FLDFIN:
    CC CRDO                             ; a new line unless a separator ended it
    XTHL                                ; HL = the format's descriptor
    CALL FRETM2                         ; free the format string
    POP H                               ; HL = the text pointer
    JMP FINPRT

;; Takes the ! field, which prints a string's first character.
SMSTRF:
    MVI C,$01                           ; a ! field is one wide
    .byte $3E                           ; MVI A,$F1: skips the POP

;; Prints the next value, a string, in a string field of width C, padding it with spaces.
ISSTRF:
    POP PSW                             ; drop the position BGSTRF kept
    DCR B                               ; count the field's last character
    CALL PLSPRT
    POP H                               ; HL = the text pointer
    POP PSW                             ; zero when no values remain
    JZ FLDFIN                           ; nothing left to print
    PUSH B                              ; keep the counts
    CALL FRMEVL                         ; the value to print
    CALL CHKSTR                         ; it must be a string
    POP B
    PUSH B
    PUSH H
    LHLD D_FC1A                         ; HL = its descriptor
    MOV B,C                             ; B = the field's width
    MVI C,$00                           ; from the first character
    MOV A,B
    PUSH PSW                            ; keep the width
    CALL LEFTUS                         ; up to the width
    CALL STRPRT                         ; print it
    LHLD D_FC1A
    POP PSW
    SUB M                               ; B = the padding after the string
    MOV B,A
    MVI A,' '                           ; pad with spaces
    INR B                               ; offsets the DCR B at UPRTSP

;; Pads a string field with B-1 spaces, then reads the separator after the value.
UPRTSP:
    DCR B
    JZ FNSTRF                           ; the padding is done
    RST 4                               ; OUTDO
    JMP UPRTSP

;; Prints a plus sign when D is nonzero, for PRINT USING's + flag.
;;
;; Keeps: A
PLSPRT:
    PUSH PSW
    MOV A,D                             ; D nonzero: a + is pending
    ORA A
    MVI A,'+'
    CNZ LCD                             ; the character output (OUTDO's)
    POP PSW
    RET
