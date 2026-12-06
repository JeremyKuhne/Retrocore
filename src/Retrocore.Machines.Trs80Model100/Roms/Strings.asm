;; MODEL 100 ROM: THE STRING PACKAGE
;;
;; Microsoft's string package, MBASIC's code nearly throughout (Mbasic/Strings.asm). A string is a 3-byte
;; descriptor, its length then its address; the evaluator's result is a descriptor's address at D_FC1A. Strings
;; are made in string space, which grows down from MEMSIZ to STKTOP, FRETOP marking its lowest string; ten
;; temporary descriptors from TEMPST hold an expression's strings until they are assigned or freed. In order:
;;
;; - STRCMP for the relations; STR$; STRCPY, STRINI, STRLIT and PUTNEW, which make strings and temporaries.
;; - STROUT and STRPRT, which print them; GETSPA, which takes string space, and GARBAG, which collects it.
;; - CAT for +; FRESTR, FREFAC and FRETMP, which free temporaries; LEN, ASC, CHR$, STRING$, SPACE$, LEFT$,
;;   RIGHT$, MID$, VAL and INSTR; the MID$ statement.
;;
;; Runs at $270C-$2B4B. Model100.asm describes the ROM as a whole and how it is named.

;; Compares the string on the stack with the string in the FAC, for the relational operators.
;;
;; It frees both strings first. The left string's descriptor is on the stack's top, with the return to DOCMP
;; under it.
;;
;; In:    D_FC1A = the right string's descriptor
;; Out:   A = 0 if equal, 1 if the left string is less, $FF if greater
STRCMP:
    CALL FRESTR                         ; HL = the right string's descriptor
    MOV A,M                             ; A = its length
    INX H
    MOV C,M                             ; BC = its text
    INX H
    MOV B,M
    POP D                               ; DE = the left string's descriptor
    PUSH B
    PUSH PSW
    CALL FRETMP                         ; HL = the left string's descriptor
    POP PSW
    MOV D,A                             ; D = the right string's length
    MOV E,M                             ; E = the left string's length
    INX H
    MOV C,M                             ; BC = the left string's text
    INX H
    MOV B,M
    POP H                               ; HL = the right string's text

;; Compares two strings a character at a time, the shorter being less when one starts the other.
;; In:    BC, E = the left string's text and length, HL, D = the right string's
;; Out:   A = 0 if equal, 1 if the left string is less, $FF if greater
CSLOOP:
    MOV A,E
    ORA D
    RZ                                  ; both ended: equal
    MOV A,D
    SUI $01
    RC                                  ; the right one ended first: A = $FF
    XRA A
    CMP E
    INR A
    RNC                                 ; the left one ended first: A = 1
    DCR D
    DCR E
    LDAX B
    INX B
    CMP M
    INX H
    JZ CSLOOP
    CMC                                 ; carry for the larger character
    JMP L_33E9

;; Runs STR$, giving the text PRINT would show for the number in the FAC as a string.
;;
;; The text FOUT leaves in its buffer is made a temporary by STRLIT, freed again, and copied into string space
;; by STRCPY, which returns into FINBCK to make the copy the result.
;;
;; In:    FAC = the number
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Entry: STR1 = makes the text at HL the result
FN_STR:
    CALL L_39E8                         ; HL = the text, ending in a zero

STR1:
    CALL STRLIT
    CALL FREFAC                         ; HL = the literal's descriptor, freed
    LXI B,FINBCK                        ; STRCPY returns into FINBCK, which drops a word and jumps to PUTNEW
    PUSH B

;; Copies the string whose descriptor HL points at into new string space.
;;
;; In:    HL = the descriptor
;; Out:   DE = DSCTMP, holding the copy's descriptor
;; Uses:  A, BC, HL
STRCPY:
    MOV A,M                             ; A = the length
    INX H
    PUSH H
    CALL GETSPA                         ; DE = space for the copy
    POP H
    MOV C,M                             ; BC = the original's characters
    INX H
    MOV B,M
    CALL STRAD2                         ; DSCTMP = the copy's descriptor
    PUSH H
    MOV L,A                             ; L = the count to move
    CALL MOVSTR
    POP D                               ; DE = DSCTMP
    RET

;; Makes room for a one-character string, for CHR$ and INKEY$.
;;
;; Out:   A = 1, DE = the string's space, HL = DSCTMP, which describes it
;; See:   <STRINI>
STRIN1:
    MVI A,$01

;; Takes A bytes of string space and describes them in DSCTMP.
;;
;; In:    A = the length
;; Out:   DE = the space, HL = DSCTMP, which describes it
;; Errors: Out of string space (14)
STRINI:
    CALL GETSPA

;; Stores the length in A and the address in DE as the descriptor in DSCTMP.
;;
;; In:    A = the length, DE = the string's address
;; Out:   HL = DSCTMP
;; Keeps: A, BC, DE
STRAD2:
    LXI H,DSCTMP
    PUSH H
    MOV M,A                             ; the length
    INX H
    MOV M,E                             ; and the address
    INX H
    MOV M,D
    POP H
    RET

;; Makes the text at HL, up to a zero or a quotation mark, a temporary string.
;;
;; The text is described in DSCTMP and PUTNEW copies it to a temporary. A closing quotation mark is skipped;
;; an unquoted string, as INPUT and READ scan them, keeps its trailing spaces.
;;
;; In:    HL = the text
;; Out:   HL = the text after the string, A = the character there (flags not set from it), D_FC1A = the
;;   temporary's descriptor, VALTYP = 3 (a string)
;; Errors: String formula too complex (16)
;; Entry: STRLTI = the text at HL+1, STRLT3 = the text at HL+1, ending at a zero or the character in B,
;;   STRLT2 = the text at HL+1, ending at a zero or the characters in B and D
STRLIT:
    DCX H

STRLTI:
    MVI B,$22                           ; ends at a quotation mark

STRLT3:
    MOV D,B                             ; and only that

STRLT2:
    PUSH H                              ; the start, less one
    MVI C,$FF                           ; C counts the characters

STRGET:
    INX H
    MOV A,M
    INR C
    ORA A
    JZ STRFIN                           ; the end of the line ends the string
    CMP D
    JZ STRFIN
    CMP B
    JNZ STRGET

STRFIN:
    CPI $22                             ; skip a closing quotation mark
    CZ CHRGTR
    XTHL                                ; the text pointer for PUTNEW, HL = the start, less one
    INX H
    XCHG                                ; DE = the string's address
    MOV A,C                             ; A = its length
    CALL STRAD2

;; Copies the descriptor in DSCTMP to the next free temporary and makes it the result, a string.
;;
;; It is jumped to, not called, with the text pointer pushed on the stack, which it pops into HL; it returns
;; to the address under that.
;;
;; In:    SP = at the text pointer, then the return address
;; Out:   HL = the text pointer, A = the character there, D_FC1A = the temporary's descriptor, VALTYP = 3 (a string)
;; Errors: String formula too complex (16), when the ten temporaries are all in use
;; Entry: PUTTMP = copies the descriptor at DE instead, and returns DE in HL
PUTNEW:
    LXI D,DSCTMP
    .byte $3E                           ; MVI A,$D5: skips the next byte

PUTTMP:
    PUSH D
    LHLD TEMPPT                         ; HL = the next free temporary
    SHLD D_FC1A                         ; D_FC1A points at it
    MVI A,$03                           ; a string
    STA VALTYP
    CALL L_3465                         ; copy the descriptor there, HL = past it
    LXI D,DSCTMP+3                      ; DSCTMP follows the temporaries: past it, TEMPPT had reached DSCTMP
    RST 3                               ; COMPAR
    SHLD TEMPPT
    POP H
    MOV A,M
    RNZ
    LXI D,ERR_ST                        ; String formula too complex
    JMP ERROR

;; Prints the text at HL+1, up to a zero or a quotation mark.
;;
;; In:    HL = the text, less one
;; See:   <STROUT>
STROUI:
    INX H

;; Prints the text at HL, up to a zero or a quotation mark: the messages of every module.
;;
;; The text is made a temporary string by STRLIT and printed by STRPRT.
;;
;; In:    HL = the text
;; Errors: String formula too complex (16)
STROUT:
    CALL STRLIT

;; Prints the string in the FAC, freeing its temporary.
;;
;; In:    D_FC1A = the descriptor
;; Entry: STRPR2 = prints D-1 characters from BC
STRPRT:
    CALL FREFAC
    CALL L_3452                         ; D = the length, BC = the characters
    INR D                               ; for the DEC that tests for none

STRPR2:
    DCR D
    RZ
    LDAX B
    RST 4                               ; OUTDO
    CPI Ascii::CR                             ; after a carriage return, the column is 0
    CZ L_4BD1
    INX B
    JMP STRPR2

;; Takes A bytes of string space, below FRETOP, collecting garbage if they don't fit.
;;
;; Remarks: the zero flag on the stack says whether it has collected yet. A failed first try jumps to GARBAG,
;; which comes back to TRYGI2 with zero set; a second failure is the error.
;;
;; In:    A = the length, which may be 0
;; Out:   DE = the space, A = the length
;; Errors: Out of string space (14)
;; Uses:  BC, HL
;; Entry: TRYGI2 = the retry after collecting, with the length and zero on the stack
GETSPA:
    ORA A                               ; zero clear: not collected yet
    .byte $0E                           ; MVI C,$F1: skips the next byte

TRYGI2:
    POP PSW
    PUSH PSW                            ; the length and the collected flag
    LHLD STKTOP                         ; DE = STKTOP, string space's floor
    XCHG
    LHLD FRETOP
    CMA                                 ; BC = -length-1
    MOV C,A
    MVI B,$FF
    DAD B
    INX H                               ; HL = FRETOP - length
    RST 3                               ; COMPAR
    JC GARBAG                           ; below STKTOP: no room
    SHLD FRETOP
    INX H
    XCHG                                ; DE = the space, just above the new FRETOP

;; Pops PSW and returns.
;;
;; Out:   A = the high byte of the word on the stack, the flags its low byte
PPSWRT:
    POP PSW
    RET

;; Collects garbage for GETSPA, or gives Out of string space if it already has.
;;
;; In:    SP = at the length and GETSPA's flag
;; Errors: Out of string space (14)
GARBAG:
    POP PSW
    LXI D,ERR_OS                        ; Out of string space
    JZ ERROR                            ; collected already
    CMP A                               ; zero: collected
    PUSH PSW
    LXI B,TRYGI2                        ; then try again
    PUSH B

;; Compacts string space: moves every string in use up to MEMSIZ, leaving the free space below FRETOP.
;;
;; Remarks: each pass looks through the string temporaries, the simple variables, the parameter blocks chained from
;; PRMPRV (on the Model 100, which has no DEF FN, one block of length 0, at PRMSTK) and the string arrays for the
;; string highest below FRETOP, keeping the best so far and its descriptor on the stack (DVARS). GRBPAS moves that
;; string up to FRETOP, points its descriptor at it, and starts another pass with FRETOP below it. Strings below
;; STREND, in the program's text, are left alone. The pass that finds none ends the collection.
;;
;; Out:   FRETOP = the bottom of the strings in use
;; Uses:  A, BC, DE, HL, TEMP8, ARYTA2, TEMP9
GARBA2:
    LHLD MEMSIZ                         ; nothing in use above the top yet

FNDVAR:
    SHLD FRETOP
    LXI H,$0000                         ; no string found yet this pass
    PUSH H
    LHLD STREND                         ; the highest so far: STREND, so strings in the program are ignored
    PUSH H
    LXI H,TEMPST

TVAR:
    XCHG
    LHLD TEMPPT                         ; DE = the end of the temporaries in use
    XCHG
    RST 3                               ; COMPAR
    LXI B,TVAR                          ; DVARS returns to TVAR for the next
    JNZ DVAR2
    LXI H,PRMPRV                        ; the parameter blocks' chain: one empty block
    SHLD TEMP9
    LHLD ARYTAB                         ; the simple variables end at the arrays
    SHLD ARYTA2
    LHLD VARTAB

SVAR:
    XCHG
    LHLD ARYTA2                         ; DE = where this block of simple variables ends
    XCHG
    RST 3                               ; COMPAR
    JZ ARYVAR
    MOV A,M                             ; A = the type, the value's length
    INX H                               ; skip the type and the name's two characters
    INX H
    INX H
    CPI $03
    JNZ SKPVAR                          ; not a string: skip the value
    CALL DVARS
    XRA A                               ; DVARS has passed the descriptor already

SKPVAR:
    MOV E,A
    MVI D,$00
    DAD D
    JMP SVAR

ARYVAR:
    LHLD TEMP9                          ; the next parameter block in the chain
    MOV E,M
    INX H
    MOV D,M
    MOV A,D
    ORA E
    LHLD ARYTAB
    JZ ARYVA4                           ; the end of the chain: the arrays
    XCHG
    SHLD TEMP9
    INX H                               ; skip the link
    INX H
    MOV E,M                             ; DE = the block's length
    INX H
    MOV D,M
    INX H
    XCHG
    DAD D                               ; its end
    SHLD ARYTA2
    XCHG                                ; and its variables, like the simple ones
    JMP SVAR

ARYVA2:
    POP B                               ; drop the pointer to the dimensions

ARYVA4:
    XCHG
    LHLD STREND                         ; the end of the arrays?
    XCHG
    RST 3                               ; COMPAR
    JZ GRBPAS
    MOV A,M                             ; A = the type
    INX H
    CALL L_3450
    PUSH H                              ; the dimensions
    DAD B                               ; HL = the next array
    CPI $03
    JNZ ARYVA2                          ; not strings: skip it
    SHLD TEMP8                          ; the array's end
    POP H
    MOV C,M                             ; skip the count of dimensions and two bytes each
    MVI B,$00
    DAD B
    DAD B
    INX H

ARYSTR:
    XCHG
    LHLD TEMP8
    XCHG
    RST 3                               ; the array's last element done?
    JZ ARYVA4
    LXI B,ARYSTR                        ; DVARS returns to ARYSTR for the next

DVAR2:
    PUSH B

;; Checks the string descriptor at HL during garbage collection: keeps it if its string is the highest yet.
;;
;; Remarks: called with two words under its return address, the highest string address so far and the
;; descriptor's end that goes with it. A string above FRETOP has been moved already.
;;
;; In:    HL = the descriptor
;; Out:   HL = past the descriptor
DVARS:
    XRA A
    ORA M                               ; A = the length
    INX H
    MOV E,M                             ; DE = the string's address
    INX H
    MOV D,M
    INX H
    RZ                                  ; an empty string has no space
    MOV B,H
    MOV C,L
    LHLD FRETOP
    RST 3                               ; COMPAR
    MOV H,B
    MOV L,C
    RC                                  ; moved already
    POP H                               ; the return address
    XTHL                                ; HL = the highest so far
    RST 3                               ; COMPAR
    XTHL
    PUSH H
    MOV H,B
    MOV L,C
    RNC                                 ; not higher
    POP B                               ; the return address
    POP PSW                             ; drop the old best
    POP PSW
    PUSH H                              ; the descriptor's end
    PUSH D                              ; and its string, the new best
    PUSH B
    RET

;; Ends a pass of garbage collection: moves the highest string found up to FRETOP, then starts the next pass.
;;
;; In:    SP = at the highest string's address, then the end of its descriptor (zero if none was found)
GRBPAS:
    POP D
    POP H
    MOV A,H
    ORA L
    RZ                                  ; none: the collection is done
    DCX H
    MOV B,M                             ; BC = the string's address
    DCX H
    MOV C,M
    PUSH H                              ; where the address goes back
    DCX H
    MOV L,M                             ; HL = the length
    MVI H,$00
    DAD B
    MOV D,B                             ; DE = the string's start
    MOV E,C
    DCX H
    MOV B,H                             ; BC = its last character
    MOV C,L
    LHLD FRETOP
    CALL BLTUC                          ; move it up to end at FRETOP, BC = its new start
    POP H
    MOV M,C                             ; the descriptor's new address
    INX H
    MOV M,B
    MOV H,B
    MOV L,C
    DCX H                               ; FRETOP goes below it
    JMP FNDVAR

;; Joins the string in the FAC and the string expression after the + at HL, for the evaluator.
;;
;; The result is built in DSCTMP and made a temporary by PUTNEW, which returns into the evaluator at TSTOP.
;;
;; In:    D_FC1A = the first string's descriptor, HL = the text at the +, B = the pending precedence
;; Out:   D_FC1A = the joined string's descriptor
;; Errors: String too long (15), Type mismatch, String formula too complex (16), Out of string space (14)
CAT:
    PUSH B                              ; the precedence, back on the stack
    PUSH H
    LHLD D_FC1A
    XTHL                                ; stack the first string's descriptor
    CALL EVAL                           ; the second operand
    XTHL                                ; stack the text pointer, HL = the first's descriptor
    CALL CHKSTR                         ; the second must be a string
    MOV A,M
    PUSH H
    LHLD D_FC1A                         ; the second's descriptor
    PUSH H
    ADD M                               ; A = the two lengths
    LXI D,ERR_LS                        ; String too long
    JC ERROR
    CALL STRINI
    POP D
    CALL FRETMP                         ; free the second
    XTHL
    CALL FRETM2                         ; and the first
    PUSH H
    LHLD DSCPTR                         ; DE = the new space
    XCHG
    CALL MOVINS                         ; the first string
    CALL MOVINS                         ; and the second after it
    LXI H,TSTOP                         ; PUTNEW returns into the evaluator
    XTHL
    PUSH H
    JMP PUTNEW

;; Copies the string whose descriptor is on the stack, under the return address, to DE.
;;
;; In:    DE = where it goes, SP = at the descriptor
;; Out:   DE = past the copy
;; Uses:  A, BC, HL
MOVINS:
    POP H
    XTHL                                ; HL = the descriptor
    MOV A,M
    INX H
    MOV C,M                             ; BC = its characters
    INX H
    MOV B,M
    MOV L,A

;; Copies L bytes from BC to DE.
;;
;; In:    BC = from, DE = to, L = the count
;; Out:   BC, DE = past the bytes, L = 0
;; Uses:  A
;; Keeps: H
MOVSTR:
    INR L                               ; for the DEC that tests for none

MOVLP:
    DCR L
    RZ
    LDAX B
    STAX D
    INX B
    INX D
    JMP MOVLP

;; Checks that the FAC holds a string and frees it if it is a temporary.
;;
;; In:    D_FC1A = the descriptor
;; Out:   HL = the descriptor
;; Errors: Type mismatch
;; See:   <FRETMP>
FRESTR:
    CALL CHKSTR

;; Frees the string in the FAC if it is the last temporary.
;;
;; In:    D_FC1A = the descriptor
;; Out:   HL = the descriptor
;; See:   <FRETMP>
FREFAC:
    LHLD D_FC1A

;; Frees the string whose descriptor HL points at, if it is the last temporary.
;;
;; In:    HL = the descriptor
;; Out:   HL = the descriptor
;; See:   <FRETMP>
FRETM2:
    XCHG

;; Frees the string whose descriptor DE points at if it is the last temporary, and its space if it is lowest.
;;
;; The descriptor still describes the string, so the caller can use it until it takes more string space.
;;
;; In:    DE = the descriptor
;; Out:   HL = the descriptor
FRETMP:
    CALL FRETMS
    XCHG
    RNZ                                 ; not the last temporary
    PUSH D
    MOV D,B                             ; DE = the string's address, less one
    MOV E,C
    DCX D
    MOV C,M                             ; C = its length
    LHLD FRETOP
    RST 3                               ; the lowest string?
    JNZ NOTLST
    MOV B,A                             ; A = 0 after the match: BC = the length
    DAD B
    SHLD FRETOP                         ; give its space back

NOTLST:
    POP H
    RET

;; Gives the last temporary descriptor back if DE points at it.
;;
;; In:    DE = the descriptor
;; Out:   zero = it was the last temporary and is free, BC = the last temporary's string address,
;;   HL = the last temporary
;; Uses:  A
;; Keeps: DE
FRETMS:
    LHLD TEMPPT
    DCX H
    MOV B,M                             ; BC = the last temporary's address
    DCX H
    MOV C,M
    DCX H
    RST 3                               ; COMPAR
    RNZ
    SHLD TEMPPT
    RET

;; Runs LEN, giving the length of the string argument.
;;
;; In:    D_FC1A = the argument's descriptor
;; Out:   FAC = the length, an integer
FN_LEN:
    LXI B,SNGFLT                        ; the result, from A
    PUSH B

;; Frees the string argument and gets its length.
;;
;; In:    D_FC1A = the descriptor
;; Out:   A = the length, zero = an empty string, D = 0, HL = the descriptor
;; Errors: Type mismatch
LEN1:
    CALL FRESTR
    XRA A
    MOV D,A                             ; D = 0, for VAL's DE = the length
    MOV A,M
    ORA A
    RET

;; Runs ASC, giving the code of the string argument's first character.
;;
;; In:    D_FC1A = the argument's descriptor
;; Out:   FAC = the code, an integer
;; Errors: Illegal function call (5), for an empty string
FN_ASC:
    LXI B,SNGFLT                        ; the result, from A
    PUSH B

;; Gets the first character of the string argument, freeing it.
;;
;; In:    D_FC1A = the descriptor
;; Out:   A = the character, DE = the string's characters, HL = the descriptor's address field + 1
;; Errors: Illegal function call (5), for an empty string
ASC2:
    CALL LEN1
    JZ FCERR                            ; an empty string
    INX H
    MOV E,M                             ; DE = the characters
    INX H
    MOV D,M
    LDAX D
    RET

;; Runs CHR$, giving the one-character string of the code in the FAC.
;;
;; In:    FAC = the code, 0 to 255
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Errors: Illegal function call (5)
FN_CHR:
    CALL STRIN1
    CALL CONINT                         ; E = the code

;; Stores the character in E as the one-character string described in DSCTMP and makes that the result.
;;
;; In:    E = the character, DSCTMP = the string, SP = at a word to drop, then the text pointer
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Entry: FINBCK = only drops the word and makes DSCTMP the result
SETSTR:
    LHLD DSCPTR                         ; the string's space
    MOV M,E

FINBCK:
    POP B                               ; drop a return: LABBCK's, SPACE2's or SETSTR's
    JMP PUTNEW

;; Runs STRING$(count, character), the character given by its code or as a string's first character.
;;
;; The evaluator jumps here at the STRING$ token. The repeat count stays on the stack, and the call to SPACE2
;; pushes the word FINBCK drops.
;;
;; In:    HL = the text, at the STRING$ token
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string), HL = the text after the ")"
;; Errors: Syntax error, Illegal function call (5), Out of string space (14)
FN_STRING:
    RST 2                               ; skip the token
    RST 1
    .byte '('                           ; SYNCHR
    CALL GETBYT                         ; E = the count
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    CALL FRMEVL                         ; the character
    RST 1
    .byte ')'                           ; SYNCHR
    XTHL                                ; stack the text pointer, HL = the count
    PUSH H
    RST 5                               ; zero = a string
    JZ STRSTR
    CALL CONINT                         ; A = the code
    JMP CALSPA

STRSTR:
    CALL ASC2                           ; A = the string's first character

CALSPA:
    POP D                               ; E = the count
    CALL SPACE2

;; Runs SPACE$, giving a string of as many spaces as the number in the FAC.
;;
;; In:    FAC = the count, 0 to 255
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Errors: Illegal function call (5), Out of string space (14)
;; Entry: SPACE2 = E copies of the character in A, for STRING$
FN_SPACE:
    CALL CONINT                         ; E = the count
    MVI A,$20

SPACE2:
    PUSH PSW
    MOV A,E
    CALL STRINI                         ; a string of E characters
    MOV B,A                             ; B = the count
    POP PSW
    INR B                               ; none?
    DCR B
    JZ FINBCK
    LHLD DSCPTR                         ; the string's space

SPLP:
    MOV M,A
    INX H
    DCR B
    JNZ SPLP
    JMP FINBCK

;; Runs LEFT$(string, count), giving the string's first characters.
;;
;; In:    DE = the text, at the ")"; on the stack, the count (in E), then the string's descriptor
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Entry: LEFT3 = RIGHT$, with the offset of the first character in A,
;;   LEFTUS = for PRINT USING: B characters from offset C of the string whose descriptor is at HL (all of it, from
;;   its start, when it is shorter than B), HL kept
FN_LEFT:
    CALL PREAM
    XRA A                               ; from the first character

LEFT3:
    XTHL                                ; stack the text pointer, HL = the descriptor
    MOV C,A                             ; C = the offset
    .byte $3E                           ; MVI A,$E5: skips the next byte

LEFTUS:
    PUSH H

LEFT2:
    PUSH H                              ; the descriptor, for FRETMP
    MOV A,M                             ; A = the length
    CMP B
    JC ALLSTR                           ; shorter than the count: all of it
    MOV A,B
    .byte $11                           ; LXI D,$000E: skips the next two bytes

ALLSTR:
    MVI C,$00
    PUSH B
    CALL GETSPA                         ; DE = the space for A characters
    POP B
    POP H
    PUSH H
    INX H
    MOV B,M                             ; HL = the string's characters
    INX H
    MOV H,M
    MOV L,B
    MVI B,$00
    DAD B                               ; from the offset
    MOV B,H
    MOV C,L
    CALL STRAD2                         ; DSCTMP = the result
    MOV L,A
    CALL MOVSTR
    POP D                               ; free the argument
    CALL FRETMP
    JMP PUTNEW

;; Runs RIGHT$(string, count), giving the string's last characters.
;;
;; In:    DE = the text, at the ")"; on the stack, the count (in E), then the string's descriptor
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
FN_RIGHT:
    CALL PREAM
    POP D                               ; DE = the descriptor
    PUSH D
    LDAX D
    SUB B                               ; the offset: the length less the count
    JMP LEFT3

;; Runs the MID$ function, MID$(string, start[, count]).
;;
;; Without a count, or with one past the end, it gives the rest of the string; with a start past the end,
;; an empty string. It returns into LEFT2 with the count and offset in B and C.
;;
;; In:    DE = the text, after the start; on the stack, the start (in E), then the string's descriptor
;; Out:   D_FC1A = the result's temporary descriptor, VALTYP = 3 (a string)
;; Errors: Illegal function call (5), for a start of 0
FN_MID:
    XCHG                                ; HL = the text
    MOV A,M
    CALL PREAM2                         ; B = the start
    INR B
    DCR B
    JZ FCERR                            ; a start of 0
    PUSH B
    CALL MIDRST                         ; E = the count
    POP PSW                             ; A = the start
    XTHL                                ; stack the text pointer, HL = the descriptor
    LXI B,LEFT2
    PUSH B
    DCR A                               ; the offset
    CMP M
    MVI B,$00
    RNC                                 ; past the end: none
    MOV C,A
    MOV A,M
    SUB C                               ; A = the characters from the offset
    CMP E
    MOV B,A
    RC                                  ; fewer than the count: those
    MOV B,E
    RET

;; Runs VAL, giving the number the string argument starts with.
;;
;; A zero is put after the string for the number reader, and the byte it replaces put back.
;;
;; In:    D_FC1A = the argument's descriptor
;; Out:   FAC = the number, 0 for an empty string
FN_VAL:
    CALL LEN1
    JZ SNGFLT                           ; an empty string is 0
    MOV E,A                             ; DE = the length
    INX H
    MOV A,M                             ; HL = the characters
    INX H
    MOV H,M
    MOV L,A
    PUSH H
    DAD D                               ; the byte after them
    MOV B,M
    SHLD VALPTR
    MOV A,B
    STA VALCHR
    MOV M,D                             ; ends them with a zero
    XTHL
    PUSH B
    DCX H
    RST 2                               ; skip leading spaces
    CALL L_3840                         ; read the number
    LXI H,$0000
    SHLD VALPTR
    POP B
    POP H
    MOV M,B                             ; the byte back
    RET

;; Checks the ")" of LEFT$ and RIGHT$ and takes their count and descriptor from the stack.
;;
;; In:    DE = the text, SP = at the return address, then the count (in E) and the string's descriptor
;; Out:   HL = the text after the ")", B = the count, DE = the word the count was in
;; Errors: Syntax error
;; Entry: PREAM2 = for MID$, without the ")" check
PREAM:
    XCHG
    RST 1
    .byte ')'                           ; SYNCHR

PREAM2:
    POP B                               ; the return address
    POP D                               ; E = the count
    PUSH B
    MOV B,E
    RET

;; Runs INSTR([start,] string, substring), giving the position of the substring in the string.
;;
;; It gives 0 when the substring is not found or the start is past the string's end, and the start for an
;; empty substring. The evaluator jumps here at the INSTR token; the result returns through SNGFLT and POPHRT.
;;
;; In:    HL = the text, at the INSTR token
;; Out:   FAC = the position, an integer, HL = the text after the ")"
;; Errors: Syntax error, Type mismatch, Illegal function call (5), for a start of 0
FN_INSTR:
    RST 2                               ; skip the token
    CALL FRMPRN                         ; "(" and the first argument
    RST 5                               ; zero = a string
    MVI A,$01                           ; then the search starts at the first character
    PUSH PSW
    JZ WUZSTR
    POP PSW
    CALL CONINT                         ; A = the start
    ORA A
    JZ FCERR                            ; a start of 0
    PUSH PSW
    RST 1
    .byte ','                           ; SYNCHR
    CALL FRMEVL                         ; the string
    CALL CHKSTR

WUZSTR:
    RST 1
    .byte ','                           ; SYNCHR
    PUSH H
    LHLD D_FC1A
    XTHL                                ; stack the string's descriptor
    CALL FRMEVL                         ; the substring
    RST 1
    .byte ')'                           ; SYNCHR
    PUSH H
    CALL FRESTR
    XCHG                                ; DE = the substring's descriptor
    POP B                               ; BC = the text pointer
    POP H                               ; HL = the string's descriptor
    POP PSW                             ; A = the start
    PUSH B
    LXI B,POPHRT                        ; restores the text pointer
    PUSH B
    LXI B,SNGFLT                        ; the result, from A
    PUSH B
    PUSH PSW
    PUSH D
    CALL FRETM2                         ; free the string
    POP D
    POP PSW
    MOV B,A                             ; B = the start
    DCR A
    MOV C,A                             ; C = the offset
    CMP M
    MVI A,$00
    RNC                                 ; past the string's end: 0
    LDAX D
    ORA A
    MOV A,B
    RZ                                  ; an empty substring: the start
    MOV A,M
    INX H
    MOV B,M                             ; HL = the string's characters
    INX H
    MOV H,M
    MOV L,B
    MVI B,$00
    DAD B                               ; from the offset
    SUB C
    MOV B,A                             ; B = the characters left to search
    PUSH B
    PUSH D
    XTHL                                ; HL = the substring's descriptor
    MOV C,M                             ; C = its length
    INX H
    MOV E,M                             ; DE = its characters
    INX H
    MOV D,M
    POP H

CHK1:
    PUSH H                              ; this position in the string
    PUSH D
    PUSH B

CHK:
    LDAX D
    CMP M
    JNZ OHWELL
    INX D
    DCR C
    JZ GOTSTR                           ; all the substring matches
    INX H
    DCR B
    JNZ CHK
    POP D                               ; the string ended first
    POP D
    POP B

RETZR1:
    POP D
    XRA A                               ; not found: 0
    RET

GOTSTR:
    POP H                               ; H = the characters left where the match started
    POP D
    POP D
    POP B
    MOV A,B                             ; the position: the count to search less those left, plus the offset, plus 1
    SUB H
    ADD C
    INR A
    RET

OHWELL:
    POP B
    POP D
    POP H
    INX H                               ; try the next position
    DCR B
    JNZ CHK1
    JMP RETZR1

;; Runs the MID$ statement, MID$(variable, start[, count]) = string, replacing characters in place.
;;
;; A variable whose string is not in string space, a literal in the program, is copied there first, but not one
;; below TXTTAB. The length never changes: the characters replaced are the fewest of the count, the replacement's
;; length and the characters from the start to the end.
;;
;; In:    HL = the text, after the MID$ token
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call (5), for a start of 0 or past the end
LHSMID:
    RST 1
    .byte '('                           ; SYNCHR
    CALL PTRGET                         ; DE = the variable
    CALL CHKSTR
    PUSH H
    PUSH D
    XCHG
    INX H
    MOV E,M                             ; DE = its characters
    INX H
    MOV D,M
    LHLD STREND
    RST 3                               ; COMPAR
    JC NCPMID                           ; in string space already
    LHLD TXTTAB
    RST 3                               ; COMPAR
    JNC NCPMID                          ; below the program: not copied
    POP H
    PUSH H
    CALL STRCPY                         ; copy it into string space
    POP H
    PUSH H
    CALL L_3465                         ; and point the variable at the copy

NCPMID:
    POP H
    XTHL                                ; stack the descriptor, HL = the text
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; the start
    ORA A
    JZ FCERR                            ; a start of 0
    PUSH PSW
    MOV A,M
    CALL MIDRST                         ; E = the count
    PUSH D
    CALL FRMEQL                         ; "=" and the replacement
    PUSH H
    CALL FRESTR
    XCHG                                ; DE = the replacement's descriptor
    POP H
    POP B                               ; C = the count
    POP PSW
    MOV B,A                             ; B = the start
    XTHL                                ; stack the text pointer, HL = the variable's descriptor
    PUSH H
    LXI H,POPHRT                        ; restores the text pointer
    XTHL
    MOV A,C
    ORA A
    RZ                                  ; a count of 0: nothing
    MOV A,M
    SUB B                               ; the characters after the start
    JC FCERR                            ; a start past the end
    INR A
    CMP C
    JC BIGLEN
    MOV A,C                             ; no more than the count

BIGLEN:
    MOV C,B                             ; BC = the offset
    DCR C
    MVI B,$00
    PUSH D
    INX H
    MOV E,M                             ; HL = the variable's characters
    INX H
    MOV H,M
    MOV L,E
    DAD B                               ; from the offset
    MOV B,A                             ; B = the characters there
    POP D
    XCHG
    MOV C,M                             ; C = the replacement's length
    INX H
    MOV A,M                             ; DE = its characters
    INX H
    MOV H,M
    MOV L,A
    XCHG
    MOV A,C
    ORA A
    RZ                                  ; an empty replacement: nothing

MIDLP:
    LDAX D
    MOV M,A
    INX D
    INX H
    DCR C
    RZ                                  ; the replacement is used up
    DCR B
    JNZ MIDLP                           ; or the variable's characters
    RET

;; Reads MID$'s optional count and its ")".
;;
;; In:    HL = the text, A = the character there
;; Out:   E = the count, 255 if there is none, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call (5)
MIDRST:
    MVI E,$FF                           ; all the characters
    CPI $29                             ; ")": no count
    JZ MID2
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; E = the count

MID2:
    RST 1
    .byte ')'                           ; SYNCHR
    RET
