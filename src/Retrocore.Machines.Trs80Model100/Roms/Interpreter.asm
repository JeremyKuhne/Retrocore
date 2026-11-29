;; MODEL 100 ROM: FNDFOR, THE ERRORS, READY AND MAIN, LINE LINKS AND SEARCH, CRUNCH, FOR, NEWSTT, GONE AND CHRGTR
;;
;; The core of Microsoft's interpreter, in MBASIC's order and nearly its code (Mbasic/Interpreter.asm and the start
;; of Statements.asm), with Level II's CRUNCH (Level2.asm), whose keyword search the Model 100's follows. In order:
;;
;; - FNDFOR searches the stack for a FOR entry, for FOR, NEXT and RETURN.
;; - The error entries load an error code into E for ERROR. ERROR first puts back the byte VAL zeroed, then hands
;;   the error to the program running when it has set ERRVEC (TEXT, TELCOM, ADDRSS, SCHEDL and the menu do), and
;;   otherwise records the line for ERL, resets the stack and goes on in ERRMOR. ERRMOR records the error for ERR,
;;   RESUME and CONT, then runs the ON ERROR GOTO line, or prints ?XX Error from ERRTAB's two letters. An error
;;   in direct mode is never trapped.
;; - READY prints Ok and falls into MAIN, the command loop. MAIN reads a line and crunches it (EDENT). A line
;;   without a number runs at once (DIRDO), unless a LOAD is reading a file, when it is ?DS; one with a number
;;   replaces the program line with that number, or is inserted before the next higher one, moving the RAM files
;;   after the program with it (INONLY to FINI).
;; - CHEAD (and LINKER, from the start) rebuilds the lines' links. SCNLIN reads a line range for LIST and
;;   DELETE, and FNDLIN finds a line by its number.
;; - CRUNCH tokenizes a line into KBUF: each reserved word in RESLST becomes its one-byte token. Numbers, strings,
;;   DATA and remarks stay as typed, but for DATA's characters with bit 7 set.
;; - FOR builds its 25-byte stack entry; NEWSTT runs a statement at a time, checking for ON COM (or MDM), ON KEY and
;;   ON TIME$ traps and for BREAK, and GONE dispatches each statement through STMDSP. CHRGTR reads the text,
;;   skipping blanks.
;;
;; Runs at $0401-$0871. Model100.asm describes the ROM as a whole and how it is named.

;; Searches the stack for the FOR entry of the loop variable at DE, or of the innermost loop when DE is 0.
;;
;; Remarks: The search starts past FNDFOR's return address and its caller's. It steps over the FOR entries of
;; other variables and stops at any other entry, such as a GOSUB's. A FOR entry is 25 bytes: the FOR token, the
;; loop variable's address, then 22 more ($16).
;;
;; In:    DE = the loop variable's address, or 0 for any loop
;; Out:   zero = set when found, HL = the FOR entry past its variable's address, BC = $16 (the rest of the
;;   entry), DE = the entry's variable when DE was 0; when not found, A = the token of the entry that ended
;;   the search, HL = the entry past its token
;; Entry: LOOPER = searches from the entry at HL
;; Uses:  A, BC, DE, HL
FNDFOR:
    LXI H,$0004                         ; skip the two return addresses
    DAD SP

LOOPER:
    MOV A,M                             ; A = the entry's token
    INX H
    CPI TK_FOR
    RNZ                                 ; any other entry ends the search
    MOV C,M                             ; BC = the loop variable's address
    INX H
    MOV B,M
    INX H
    PUSH H
    MOV H,B
    MOV L,C
    MOV A,D                             ; DE = 0 matches any FOR
    ORA E
    XCHG                                ; DE = this loop's variable
    JZ POPGOF
    XCHG
    RST 3                               ; COMPAR: zero when it is the variable in DE

POPGOF:
    LXI B,$0016                         ; from here to the next entry
    POP H
    RZ                                  ; found
    DAD B
    JMP LOOPER

;; Resets the stack from SAVSTK and goes to STPRDY, which prints Ok and enters MAIN.
READYR:
    LXI B,STPRDY                        ; where ERESET goes on
    JMP ERESET

;; Ends a run that has gone past the program's last line, with a No RESUME error if an ON ERROR handler is still
;; running.
PRGEND:
    LHLD CURLIN
    MOV A,H
    ANA L
    INR A                               ; zero in direct mode, line $FFFF
    JZ ENDCNJ
    LDA ONEFLG                          ; nonzero while a handler runs
    ORA A
    MVI E,ERR_NR
    JNZ ERROR

ENDCNJ:
    JMP ENDCON

    ; Nothing reaches this jump.
    JMP ERROR

;; Reports a Syntax error in a DATA statement against the DATA line (DATLIN), not the line READ is on.
DATSNE:
    LHLD DATLIN
    SHLD CURLIN                         ; report the error against the DATA line

;; Reports a Syntax error through <ERROR>.
SNERR:
    MVI E,ERR_SN
    .byte $01                           ; LXI B,$0B1E: skips the next two bytes

;; Reports a Division by zero (?/0) through <ERROR>.
DV0ERR:
    MVI E,ERR_DV0
    .byte $01                           ; LXI B,$011E: skips the next two bytes

;; Reports a NEXT without FOR through <ERROR>.
NFERR:
    MVI E,ERR_NF
    .byte $01                           ; LXI B,$0A1E: skips the next two bytes

;; Reports an array dimensioned twice (?DD) through <ERROR>.
DDERR:
    MVI E,ERR_DD
    .byte $01                           ; LXI B,$141E: skips the next two bytes

;; Reports a RESUME without error (?RW) through <ERROR>.
RWERR:
    MVI E,ERR_RW
    .byte $01                           ; LXI B,$061E: skips the next two bytes

;; Reports an Overflow through <ERROR>.
OVERR:
    MVI E,ERR_OV
    .byte $01                           ; LXI B,$161E: skips the next two bytes

;; Reports a Missing operand through <ERROR>.
MOERR:
    MVI E,ERR_MO
    .byte $01                           ; LXI B,$0D1E: skips the next two bytes

;; Reports a Type mismatch through <ERROR>.
TMERR:
    MVI E,ERR_TM

;; Reports the error whose code is in E: hands it to the program's own error routine when one is set, and
;; otherwise records its line for ERL, resets the stack and goes on in <ERRMOR>.
;;
;; Remarks: An error in VAL leaves a zero after VAL's string; ERROR puts the byte back (VALPTR, VALCHR). TEXT,
;; TELCOM, ADDRSS, SCHEDL and the menu catch errors by setting ERRVEC, which ERROR jumps to with E still the code;
;; BASIC sets it too while CLOAD reads the tape and while EDIT runs. In a program, the line becomes the current line
;; (DOT) for LIST . and EDIT .
;;
;; In:    E = the error code
;; Entry: ERRESM = skips VAL's byte, ERRVEC and the setting of ERRLIN and DOT, ERESET = resets the stack and goes on
;;   at BC instead of ERRMOR
ERROR:
    XRA A
    STA D_FCA7
    LHLD VALPTR                         ; the byte VAL zeroed, if VAL was running
    MOV A,H
    ORA L
    JZ ERROR_1
    LDA VALCHR                          ; put it back
    MOV M,A
    LXI H,$0000
    SHLD VALPTR

ERROR_1:
    EI
    LHLD ERRVEC
    PUSH H
    MOV A,H
    ORA L
    RNZ                                 ; a program's own error routine takes it
    LHLD CURLIN
    SHLD ERRLIN                         ; the line ERL returns
    MOV A,H
    ANA L
    INR A                               ; zero in direct mode, line $FFFF
    JZ ERRESM
    SHLD DOT

ERRESM:
    LXI B,ERRMOR                        ; where ERESET goes on

ERESET:
    LHLD SAVSTK                         ; the stack as it was at the statement's start
    JMP STKERR

;; Records the error for ERR, RESUME and CONT, then runs the ON ERROR GOTO handler, or prints ?XX Error and
;; returns to command level.
;;
;; Remarks: Entered on the stack that STKERR has reset, with STKERR's zero word on it. A handler takes the error
;; unless one is running already (ONEFLG), when the error is fatal, or the error is in direct mode. Otherwise the
;; letters come from ERRTAB, two to a code: codes 1 to 22 are the general errors, codes 50 to 58 the file errors,
;; which follow them, and any other code is ?UE.
;;
;; In:    E = the error code
ERRMOR:
    POP B                               ; the zero word STKERR left
    MOV A,E
    MOV C,E                             ; C keeps the code
    STA ERRFLG                          ; the code ERR returns
    LHLD SAVTXT                         ; the failing statement
    SHLD ERRTXT                         ; where RESUME restarts
    XCHG
    LHLD ERRLIN
    MOV A,H
    ANA L
    INR A                               ; zero in direct mode, line $FFFF
    JZ NTMDCN_1                         ; direct mode: zero set, so no handler
    SHLD OLDLIN                         ; where CONT goes on
    XCHG
    SHLD OLDTXT

NTMDCN:
    LHLD ONELIN                         ; the ON ERROR GOTO line, 0 if none
    MOV A,H
    ORA L
    XCHG                                ; DE = the handler line

NTMDCN_1:
    LXI H,ONEFLG
    JZ NOTRAP                           ; no ON ERROR GOTO
    ANA M
    JNZ NOTRAP                          ; an error in the handler is fatal
    DCR M                               ; ONEFLG = $FF: the handler runs
    XCHG
    JMP GONE4                           ; run the handler line

NOTRAP:
    XRA A
    MOV M,A                             ; no handler runs
    MOV E,C                             ; E = the error code
    CALL L_4BB8                         ; start a new line if the cursor is not at its start
    MOV A,E
    CPI ERR_CF+1                        ; past the last file error
    JNC UPERR
    CPI ERR_IE                          ; a file error
    JNC NTDER2
    CPI ERR_MO+1                        ; a general error
    JC LEPSKP

UPERR:
    MVI A,ERR_UE+ERR_IE-ERR_MO-1        ; less the gap below: ?UE

NTDER2:
    SUI ERR_IE-ERR_MO-1                 ; a file error's letters follow the 22 general errors'
    MOV E,A

LEPSKP:
    MVI D,$00
    LXI H,ERRTAB-2                      ; HL = the code's two letters
    DAD D
    DAD D
    MVI A,'?'
    RST 4                               ; OUTDO
    MOV A,M
    RST 4
    RST 2                               ; CHRGTR: the second letter, which may be a digit
    RST 4
    LXI H,ERRMSG                        ; " Error"
    PUSH H
    LHLD ERRLIN
    XTHL                                ; HL = the message, the error's line on the stack

;; Prints the message at HL, then " in " and the error's line unless in direct mode, then Ok.
;;
;; In:    HL = the message; the error's line number is on the stack's top
ERRFIN:
    CALL STROUT
    POP H                               ; HL = the error's line
    MOV A,H
    ANA L
    INR A                               ; zero in direct mode, line $FFFF
    CNZ L_39CC                          ; INPRT: print " in " and the line
    .byte $3E                           ; MVI A,$C1: skips the next byte

;; Discards the stack's top entry, then prints Ok and enters <MAIN> (<READY>).
STPRDY:
    POP B

;; Finishes any printer and file output, prints Ok and enters <MAIN>.
READY:
    CALL L_4B92                         ; FINLPT: ends the printer's line, output to the screen
    CALL L_4F45                         ; close the file a LOAD was reading
    CALL L_4BB8                         ; start a new line if the cursor is not at its start
    LXI H,REDDY
    CALL STROUT

;; The command loop: reads a line and crunches it, running it at once or putting it into the program.
;;
;; Remarks: In direct mode CURLIN is $FFFF, and SAVTXT is the colon at $F66D, just after INPSUB's routine, a
;; statement's end. A line number too large for LINGET is a Syntax error, except in a file being loaded.
MAIN:
    LXI H,$FFFF                         ; direct mode
    SHLD CURLIN
    LXI H,$F66D                         ; a colon in the RAM code's block
    SHLD SAVTXT

NTAUTO:
    CALL INLIN                          ; read the line into BUF
    JC MAIN                             ; BREAK
    RST 2                               ; CHRGTR: carry when it starts with a digit
    INR A                               ; zero for an empty line, carry kept
    DCR A
    JZ MAIN
    PUSH PSW                            ; carry = the line has a number
    CALL LINGET                         ; DE = the line number, 0 if none
    JNC NTAUTO_1
    CALL L_421A                         ; zero when no file is being loaded
    JZ SNERR

NTAUTO_1:
    DCX H                               ; back over the blanks LINGET skipped after the number
    MOV A,M
    CPI ' '
    JZ NTAUTO_1
    CPI $09
    JZ NTAUTO_1
    INX H
    MOV A,M
    CPI ' '                             ; drop one space after the number
    CZ L_3457                           ; INX H

;; Crunches the line at HL, runs it when it has no line number, and otherwise puts it into the program.
;;
;; Remarks: The caller has pushed AF with carry set when the line has a number. Such a line replaces the line
;; with that number, or is inserted before the next higher one. A number alone deletes its line, with an
;; Undefined line error when there is none. The DO and CO files, which follow the program in RAM, move with it:
;; DOSTRT, COSTRT and the word at $FAD8 grow or shrink by the change in length. The variables are cleared after
;; (L_3F28), keeping PTRFIL, the file a LOAD is reading. It does not return: it ends in GONE or MAIN.
;;
;; In:    HL = the line, past any line number, DE = the line number
EDENT:
    PUSH D
    CALL CRUNCH                         ; BC = the line's length in the program
    POP D
    POP PSW                             ; carry = the line has a number
    SHLD SAVTXT                         ; for resuming a direct statement
    JNC L_4F1C                          ; DIRDO: none, run it, or ?DS during a LOAD
    PUSH D                              ; the line number
    PUSH B                              ; and the length
    XRA A
    STA D_FB97
    RST 2                               ; CHRGTR: zero when only the number was typed
    ORA A
    PUSH PSW
    XCHG
    SHLD DOT                            ; the line becomes the current line
    XCHG
    CALL FNDLIN                         ; BC = the line, or where it goes
    JC INONLY                           ; it exists
    POP PSW
    PUSH PSW
    JZ ULERR                           ; deleting a line that isn't there: Undefined line
    ORA A                               ; carry clear: nothing to delete

;; Deletes the old line, when carry says there is one, and moves the files after the program down with it.
INONLY:
    PUSH B
    JNC INONLY_1
    CALL DEL                            ; BC = the new end, DE = the old end (VARTAB)
    MOV A,C                             ; BC = the old line's length, negative
    SUB E
    MOV C,A
    MOV A,B
    SBB D
    MOV B,A
    LHLD DOSTRT
    DAD B
    SHLD DOSTRT
    LHLD COSTRT
    DAD B
    SHLD COSTRT
    LHLD D_FAD8
    DAD B
    SHLD D_FAD8

INONLY_1:
    POP D                               ; DE = the place to insert
    POP PSW                             ; zero = a number alone
    PUSH D                              ; where FINI starts relinking
    JZ FINI
    POP D
    LXI H,$0000
    SHLD ONELIN                         ; a changed program has no ON ERROR GOTO

;; Opens room for the new line at DE, moving the rest of the program and the files after it up, and copies the
;; crunched line in from KBUF.
LEVFRE:
    LHLD VARTAB                         ; the end of the program and the files after it
    XTHL                                ; HL = the length, in its place the end
    POP B                               ; BC = the old end
    PUSH H
    DAD B                               ; HL = the new end
    PUSH H
    CALL BLTU                           ; move the rest of the program up
    POP H
    SHLD VARTAB
    XCHG                                ; HL = the new line
    MOV M,H                             ; a nonzero link, so CHEAD goes on
    POP B                               ; BC = the length
    POP D                               ; DE = the line number
    PUSH H                              ; where FINI starts relinking
    INX H
    INX H
    MOV M,E                             ; the line number
    INX H
    MOV M,D
    INX H
    LXI D,KBUF                          ; the crunched line
    PUSH H
    LHLD DOSTRT                         ; the files after the program move up by the length
    DAD B
    SHLD DOSTRT
    LHLD COSTRT
    DAD B
    SHLD COSTRT
    LHLD D_FAD8
    DAD B
    SHLD D_FAD8
    POP H

MLOOPR:
    LDAX D
    MOV M,A
    INX H
    INX D
    ORA A
    JNZ MLOOPR

;; Relinks the program from the line on the stack, clears the variables and goes back to MAIN.
FINI:
    POP D
    CALL CHEAD
    LHLD PTRFIL                         ; keep the file a LOAD is reading
    SHLD TEMP2
    CALL L_3F28                         ; clear the variables
    LHLD TEMP2
    SHLD PTRFIL
    JMP MAIN

;; Rebuilds the links of all the program's lines (<CHEAD> from TXTTAB).
LINKER:
    LHLD TXTTAB
    XCHG

;; Rebuilds the links of the program's lines from the line at DE to the end.
;;
;; Remarks: A line ends at its zero byte; the Model 100's lines hold no binary constants, so no zero byte comes
;; before it.
;;
;; In:    DE = the first line to relink
;; Uses:  A, DE, HL
CHEAD:
    MOV H,D
    MOV L,E
    MOV A,M                             ; a zero link ends the program
    INX H
    ORA M
    RZ
    INX H                               ; skip the line number
    INX H

CZLOOP:
    INX H
    XRA A

CZLOOP_1:
    CMP M                               ; find the line's zero byte
    INX H
    JNZ CZLOOP_1
    XCHG
    MOV M,E                             ; store the link
    INX H
    MOV M,D
    JMP CHEAD

;; Reads a line range (n, n-, -n, n-m or nothing) for LIST and DELETE, then finds its first line.
;;
;; Remarks: The range's last line number, 65530 when none is given, is left on the stack's top for the caller.
;;
;; In:    HL = the text, at the range, zero = set when the statement ends there
;; Out:   DE = the first line number, BC = that line or the next, carry = set when it exists (<FNDLIN>)
;; Errors: Syntax error after the range
SCNLIN:
    LXI D,$0000                         ; from the start
    PUSH D
    JZ ALLLST                           ; no range: all of it
    POP D
    CALL LINSPC                         ; DE = the first line number
    PUSH D
    JZ SNGLIN                           ; that line alone
    RST 1
    .byte TK_MINUS                      ; SYNCHR

ALLLST:
    LXI D,$FFFA                         ; 65530: to the end
    CNZ LINSPC                          ; DE = the last line number
    JNZ SNERR

SNGLIN:
    XCHG                                ; HL = the last line number
    POP D                               ; DE = the first

;; Leaves HL on the stack under the return address, then finds the line DE (<FNDLIN>).
FNDLN1:
    XTHL
    PUSH H

;; Finds the program line whose number is in DE.
;;
;; In:    DE = the line number
;; Out:   carry = set when found: BC = the line, HL = the next line; else BC = the first line with a higher
;;   number, HL = the line after that, or, past the program's end (zero = set), BC = HL = its zero link
;; Entry: LOOP = searches from the line at HL
;; Uses:  A
;; Keeps: DE
FNDLIN:
    LHLD TXTTAB

LOOP:
    MOV B,H                             ; BC = this line
    MOV C,L
    MOV A,M                             ; a zero link ends the program
    INX H
    ORA M
    DCX H
    RZ                                  ; not found
    INX H
    INX H
    MOV A,M                             ; HL = the line's number
    INX H
    MOV H,M
    MOV L,A
    RST 3                               ; COMPAR: compare it with DE
    MOV H,B                             ; HL = the next line
    MOV L,C
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    CMC
    RZ                                  ; found: carry set
    CMC
    RNC                                 ; past it: carry clear
    JMP LOOP

;; Crunches the line at HL into KBUF: each reserved word becomes its token, the rest is copied as typed.
;;
;; Remarks: The words are matched in RESLST's order, each against the text in uppercase, so a word inside a
;; variable's name is crunched too (TOTAL is TO and TAL). GOTO matches with blanks anywhere after its first
;; letter, so GO TO is GOTO. A question mark is PRINT. A colon goes before ELSE, and an apostrophe is stored as
;; :REM'. Strings, the rest of a DATA statement up to a colon, and the rest of the line after REM or an
;; apostrophe are copied as typed. Numbers stay as text: digits, the colon and the semicolon are copied as they
;; are. A character with bit 7 set is dropped everywhere but in a string and a remark, DATA included. This is Level
;; II's CRUNCH; the dropped characters are the Model 100's, and so is the route by which the text after an
;; apostrophe's :REM' is copied as typed (STUFFH and NODATT).
;;
;; In:    HL = the line, ending in a zero byte
;; Out:   KBUF = the crunched line and three zero bytes, HL = KBUF-1, BC = the line's length in the program:
;;   the bytes crunched plus 5, for its zero byte, link and line number
CRUNCH:
    XRA A
    STA DORES                           ; not inside DATA or a remark yet
    MOV C,A                             ; C counts the bytes of the crunched line
    LXI D,KBUF

KLOOP:
    MOV A,M
    CPI ' '
    JZ STUFFH                           ; blanks are kept as typed
    MOV B,A                             ; B = the character, for a string's end
    CPI '"'
    JZ STRNG                            ; a string is copied as typed
    ORA A
    JZ CRDONE                           ; the line's end
    INX H
    ORA A
    JM KLOOP                            ; bit 7 set: dropped
    DCX H
    LDA DORES
    ORA A
    MOV A,M
    JNZ STUFFH                          ; inside DATA: copied as typed
    CPI '?'                             ; ? is PRINT
    MVI A,TK_PRINT
    JZ STUFFH
    MOV A,M
    CPI '0'                             ; below 0: may start a word
    JC MUSTCR
    CPI '<'                             ; digits, the colon and the semicolon are copied
    JC STUFFH

;; Looks for a reserved word at HL, folding a lowercase first letter to uppercase in the line itself.
MUSTCR:
    PUSH D                              ; the output pointer
    LXI D,RESLST-1
    PUSH B
    LXI B,NOTRES                        ; where the search returns
    PUSH B
    MVI B,$7F                           ; the token counter: the first word is $80
    MOV A,M
    CPI 'a'
    JC TRYAGA
    CPI 'z'+1
    JNC TRYAGA
    ANI $5F                             ; uppercase
    MOV M,A

TRYAGA:
    MOV C,M                             ; C = the character to match
    XCHG                                ; HL walks RESLST, DE the line

LOPSKP:
    INX H                               ; to the next word: its first byte has bit 7 set
    ORA M
    JP LOPSKP
    INR B                               ; B = that word's token
    MOV A,M
    ANI $7F                             ; its first letter
    RZ                                  ; $80 alone ends the list: not a word
    CMP C
    JNZ LOPSKP                          ; a different first letter
    XCHG
    PUSH H                              ; the text, to try the next word from

LOPPSI:
    INX D
    LDAX D                              ; bit 7 set: the next word, so all the letters matched
    ORA A
    JM FOUND
    MOV C,A                             ; C = the letter the word expects next
    MOV A,B
    CPI TK_GOTO
    JNZ NTGOTO
    RST 2                               ; CHRGTR: GOTO allows blanks
    DCX H

NTGOTO:
    INX H
    MOV A,M
    CPI 'a'                             ; uppercase for the comparison only
    JC NOTLW1
    ANI $5F

NOTLW1:
    CMP C
    JZ LOPPSI                           ; the letter matches: compare the next
    POP H                               ; back to the start of the text
    JMP TRYAGA

FOUND:
    MOV C,B                             ; C = the token
    POP PSW                             ; drop the saved text
    XCHG                                ; HL = RESLST's pointer, DE = the word's last letter
    RET

;; Stores the word's token, or the character when no word matched, with a colon before ELSE and ':REM' before
;; an apostrophe.
;;
;; In:    C = the token or the character, DE = the text at the word's last letter or at the character; the count and
;;   the output pointer are on the stack
NOTRES:
    XCHG
    MOV A,C                             ; A = the token or the character
    POP B                               ; the character and the count
    POP D                               ; the output pointer
    XCHG                                ; HL = the output pointer, DE = the text
    CPI TK_ELSE
    MVI M,':'                           ; ELSE gets a colon before it
    JNZ CKSNGQ
    INR C
    INX H

CKSNGQ:
    CPI TK_APOSTROPHE
    JNZ NTSNGT
    MVI M,':'                           ; an apostrophe is :REM'
    INX H
    MVI B,TK_REM
    MOV M,B
    INX H
    INR C
    INR C

NTSNGT:
    XCHG

;; Stores the byte in A and follows DATA, the colon that ends it, REM and the apostrophe.
STUFFH:
    INX H
    STAX D
    INX D
    INR C
    SUI ':'                             ; a colon ends DATA
    JZ COLIS
    CPI TK_DATA-':'
    JNZ NODATT

COLIS:
    STA DORES                           ; nonzero inside DATA, zero after a colon

NODATT:
    SUI TK_REM-':'                      ; REM: copy the rest of the line
    JZ NODATT_1
    SUI TK_APOSTROPHE-TK_REM            ; and after an apostrophe
    JNZ KLOOP

NODATT_1:
    MOV B,A                             ; B = 0: only the line's end stops the copy

KRNSTR:
    MOV A,M
    ORA A
    JZ CRDONE                           ; the line ended inside a string or remark
    CMP B
    JZ STUFFH                           ; the string's closing quote

STRNG:
    INX H
    STAX D
    INR C
    INX D
    JMP KRNSTR

;; Ends the crunched line with three zero bytes and gives its length plus 5 in BC.
CRDONE:
    LXI H,$0005                         ; the zero byte, link and line number
    MOV B,H
    DAD B
    MOV B,H
    MOV C,L
    LXI H,KBUF-1                        ; for running it at once
    STAX D                              ; the line's zero byte
    INX D
    STAX D                              ; and a zero link, so a direct line looks like the program's end
    INX D
    STAX D
    RET

;; FOR: assigns the start value, drops any loop on the same variable started by this same FOR, and stacks the
;; loop's 25-byte entry.
;;
;; Remarks: The entry, from the top of the stack: the FOR token, the loop variable's address (TEMP, where LET
;; left it), the step's sign, the variable's type less 3, 16 bytes of step and limit, the FOR's line and the text
;; pointer at the statement's end (ENDFOR). An integer loop's step and limit are the last 4 of the 16; a
;; single-precision loop's, 8; a double's take all 16. The sign is 1 or $FF, or 2 for a step of zero.
;;
;; In:    HL = the text after FOR
;; Errors: Type mismatch for a string variable
ST_FOR:
    MVI A,$64                           ; no subscripts: the loop variable is simple
    STA SUBFLG
    CALL ST_LET                         ; the start value
    POP B                               ; drop the return to NEWSTT
    PUSH H
    CALL ST_DATA                        ; HL = the end of the FOR statement
    SHLD ENDFOR                         ; to recognize an entry from this same FOR
    LXI H,$0002                         ; HL = the stack above the text pointer
    DAD SP

;; Looks for a FOR entry on the loop variable DE made by this same FOR, and drops it with everything above it.
LPFORM:
    CALL LOOPER                         ; the next FOR entry on the variable in DE
    JNZ NOTOL                           ; none: nothing to drop
    DAD B                               ; HL = past the matching entry
    PUSH D                              ; keep the variable's address
    DCX H
    MOV D,M                             ; DE = the entry's end-of-FOR text pointer, its last word
    DCX H
    MOV E,M
    INX H
    INX H
    PUSH H
    LHLD ENDFOR
    RST 3                               ; COMPAR: made by this FOR statement?
    POP H
    POP D
    JNZ LPFORM                          ; another FOR on the variable: keep looking
    POP D                               ; DE = the text pointer
    SPHL                                ; drop the old entry and everything above it
    SHLD SAVSTK
    .byte $0E                           ; MVI C,$D1: skips the next byte

;; Builds the new FOR entry: checks the stack's room, stacks ENDFOR and the line, then the limit and step by the
;; loop variable's type.
NOTOL:
    POP D
    XCHG
    MVI C,$0C                           ; 24 bytes of room
    CALL GETSTK
    PUSH H
    LHLD ENDFOR
    XTHL                                ; stack the end of the FOR statement
    PUSH H
    LHLD CURLIN
    XTHL                                ; stack the FOR's line number
    RST 1
    .byte TK_TO                         ; SYNCHR
    RST 5                               ; GETYPE
    JZ TMERR                            ; a string can't loop
    PUSH PSW                            ; the type's flags: carry clear for a double
    CALL FRMEVL                         ; the limit
    POP PSW
    PUSH H
    JNC DBLFOR                          ; a double-precision loop
    JP SNGFOR                           ; positive: a single-precision loop
    CALL FN_CINT                        ; HL = the integer limit
    XTHL                                ; stack the limit, HL = the text
    LXI D,$0001                         ; the default STEP of 1
    MOV A,M
    CPI TK_STEP
    CZ GETINT                           ; DE = the step
    PUSH D                              ; stack the step
    PUSH H
    XCHG
    CALL L_341B                         ; A = the sign of the step
    JMP STPSGN

;; Stacks the double-precision limit and step of a FOR, 8 bytes each, and the step's sign.
DBLFOR:
    CALL FN_CDBL
    POP D
    LXI H,$FFF8                         ; room for the limit
    DAD SP
    SPHL
    PUSH D
    CALL L_3487                         ; copy the FAC there
    POP H
    MOV A,M
    CPI TK_STEP
    LXI D,D_3286                        ; the default step, 1.0
    MVI A,$01                           ; and its sign
    JNZ DBLFOR_1
    RST 2                               ; CHRGTR
    CALL FRMEVL                         ; the step
    PUSH H
    CALL FN_CDBL
    RST 6                               ; SIGN
    LXI D,FAC
    POP H

DBLFOR_1:
    MOV B,H
    MOV C,L
    LXI H,$FFF8                         ; room for the step
    DAD SP
    SPHL
    PUSH PSW
    PUSH B
    CALL L_3465                         ; copy the step from DE
    POP H
    POP PSW
    JMP STPSGN_2

;; Stacks the single-precision limit and step of a FOR, 4 bytes each, with 8 bytes of padding, and the step's
;; sign.
SNGFOR:
    CALL FN_CSNG
    CALL L_343D                         ; BCDE = the limit
    POP H                               ; HL = the text
    PUSH B                              ; stack the limit
    PUSH D
    LXI B,$1041                         ; BCDE = 1.0, the default step
    LXI D,$0000
    MOV A,M
    CPI TK_STEP
    MVI A,$01                           ; the sign of the default step
    JNZ STPSGN_1
    CALL FRMCHK                         ; the step
    PUSH H
    CALL FN_CSNG
    CALL L_343D                         ; BCDE = the step
    RST 6                               ; SIGN: A = the sign of the step

;; Finishes the FOR entry: the step and padding (all padding for an integer loop), the type and sign word, the
;; variable and the token, then goes on to the next statement.
;;
;; Entry: PUTFID = stacks only the FOR token's byte, the rest of the entry stacked
STPSGN:
    POP H                               ; HL = the text

STPSGN_1:
    PUSH D                              ; a single's step, then padding to 16 bytes
    PUSH B
    PUSH B
    PUSH B
    PUSH B
    PUSH B

STPSGN_2:
    ORA A
    JNZ STPSGN_3
    MVI A,$02                           ; a step of zero

STPSGN_3:
    MOV C,A                             ; C = the sign of the step
    RST 5                               ; GETYPE
    MOV B,A                             ; B = the type less 3
    PUSH B
    PUSH H
    LHLD TEMP                           ; the loop variable's address
    XTHL

PUTFID:
    MVI B,TK_FOR
    PUSH B
    INX SP                              ; only the token's byte

;; Runs the next statement: first any ON COM, ON KEY or ON TIME$ trap that is due and BREAK or pause, then the
;; statement after a colon, or the next line.
;;
;; In:    HL = the text after the last statement
;; Entry: NEWSTT_1 = without the trap checks, GONE4 = runs the line whose link is at HL
NEWSTT:
    CALL RCVX                           ; nonzero: RS-232 has a character
    CNZ L_4028                          ; ON COM's trap
    LDA D_F654                          ; nonzero: a function key or the clock has an event
    ORA A
    CNZ L_402B                          ; ON KEY's and ON TIME$'s traps

NEWSTT_1:
    CALL L_13F3                         ; BREAK stops, Control-S pauses
    SHLD SAVTXT                         ; where CONT and errors find the statement
    XCHG
    LXI H,$0000
    DAD SP
    SHLD SAVSTK                         ; the stack to recover after an error
    XCHG
    MOV A,M
    CPI ':'                             ; another statement on this line
    JZ GONE
    ORA A
    JNZ SNERR                           ; anything but the line's end is a syntax error
    INX H                               ; HL = the next line's link

GONE4:
    MOV A,M
    INX H
    ORA M
    JZ PRGEND                           ; a zero link: the program has run out
    INX H
    MOV E,M                             ; DE = the new line's number
    INX H
    MOV D,M
    XCHG
    SHLD CURLIN                         ; the line being run

NOTTRC:
    XCHG

;; Gets the first character of a statement and runs it, returning to NEWSTT afterwards.
;;
;; In:    HL = the text, just before the statement
;; Entry: GONE3 = with the statement's first character fetched (A and the flags from CHRGTR), NEWSTT already
;;   stacked, GONE2 = the same, the character not the end
GONE:
    RST 2                               ; CHRGTR: A = the statement's first character
    LXI D,NEWSTT                        ; NEWSTT is every statement's return address
    PUSH D

GONE3:
    RZ                                  ; an empty statement does nothing

GONE2:
    SUI $80
    JC ST_LET                           ; not a token: an assignment
    CPI $40
    JNC ISMID                          ; past the statements: maybe a MID$ assignment
    RLC                                 ; two bytes per entry of STMDSP
    MOV C,A
    MVI B,$00
    XCHG
    LXI H,STMDSP
    DAD B
    MOV C,M
    INX H
    MOV B,M
    PUSH B                              ; the handler becomes the return address
    XCHG                                ; HL = the text, then fetch the next character

;; Fetches the next character of the program text, skipping blanks.
;;
;; In:    HL = the text, just before the character
;; Out:   HL = the text at the character, A = the character, carry = set for a digit, zero = set for the end of
;;   a statement (a colon or zero)
;; Entry: CHRGT2 = fetches the character at HL
CHRGTR:
    INX H

CHRGT2:
    MOV A,M
    CPI ':'
    RNC                                 ; the colon and above: a colon gives zero

;; Finishes CHRGTR for characters below the colon: skips blanks, and flags digits and the end.
CHRCON:
    CPI ' '
    JZ CHRGTR                           ; spaces are skipped
    CPI $0B
    JNC NOTLFT

;; Skips tabs and line feeds, and returns other control characters as they are.
NOTCON:
    CPI $09                             ; a tab or line feed is skipped
    JNC CHRGTR

;; Sets carry for a digit and zero for a zero byte.
NOTLFT:
    CPI '0'
    CMC                                 ; carry for a digit
    INR A
    DCR A                               ; zero for the zero byte
    RET
