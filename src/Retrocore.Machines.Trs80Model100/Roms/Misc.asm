;; MODEL 100 ROM: BLTU AND GETSTK, THE ON COM, ON KEY AND ON TIME$ TRAPS, RESTORE, STOP, END, CONT, CLEAR AND
;; NEXT
;;
;; Microsoft's memory checks, clears, stops and NEXT, in Level II's order and nearly its code (Level2.asm), with
;; the Model 100's own trap states between them:
;;
;; - BLTU moves a block up; GETSTK and REASON check the room below the stack, and OMERR reports its lack.
;; - RUNC and CLEARC clear the variables for RUN, NEW and CLEAR; STKINI and STKERR reset the stack.
;; - TRPON to TRPINI keep the states of the ten traps, COM, TIME$ and the eight function keys, and TRPCNT, the
;;   count NEWSTT tests; TRPCOM and TRPCHK start a trap's GOSUB.
;; - RESTORE, STOP, END and CONT; ISLET; CLEAR; NEXT; and ISFLIO, which tests for file input or output.
;;
;; Runs at $3EF0-$4221. Model100.asm describes the ROM as a whole and how it is named.

;; Checks that the destination leaves room below the stack (REASON), then moves a block up in memory (BLTUC).
;;
;; In:    HL = the destination of the block's top byte, DE = the block's first byte, BC = its top byte
;; Out:   HL = DE, BC = the destination of the first byte
;; Errors: Out of memory when there is no room
BLTU:
    CALL REASON                         ; room below the stack?

;; Copies bytes downward from BC to HL until the source reaches DE, which moves a block up in memory.
;;
;; In:    BC = the block's top byte, HL = its destination, DE = the block's first byte
;; Out:   HL = DE, BC = the destination of the first byte
;; Keeps: DE
BLTUC:
    PUSH B
    XTHL                                ; swap HL and BC
    POP B

BLTLOP:
    RST 3                               ; COMPAR: zero once the source reaches DE
    MOV A,M
    STAX B
    RZ
    DCX B
    DCX H
    JMP BLTLOP

;; Checks that 2*C bytes fit above the arrays and below the stack (REASON).
;;
;; In:    C = the number of words needed
;; Out:   B = 0
;; Errors: Out of memory
;; Keeps: C, DE, HL
GETSTK:
    PUSH H
    LHLD STREND                         ; HL = the arrays' end
    MVI B,$00
    DAD B
    DAD B                               ; plus 2*C
    .byte $3E                           ; MVI A,$E5: skips the PUSH

;; Checks that HL is at least 120 bytes below the stack.
;;
;; In:    HL = the highest address that will be used
;; Errors: Out of memory, through OMERR
;; Keeps: BC, DE, HL
REASON:
    PUSH H
    MVI A,$88                           ; HL = $FF88 less the address, -120 less it
    SUB L
    MOV L,A
    MVI A,$FF
    SBB H
    MOV H,A
    JC OMERR                            ; an address that high can never fit
    DAD SP                              ; carry if SP is at least 120 above it
    POP H
    RC                                  ; room enough

;; Reports Out of memory, after rebuilding the program's links, with SAVSTK at STKTOP less 2.
;;
;; Remarks: The error comes back through <ERROR> to a stack reset to SAVSTK, so every FOR and GOSUB is dropped.
;;
;; Errors: Out of memory
OMERR:
    CALL LINKER                         ; rebuild the program's links
    LHLD STKTOP
    DCX H                               ; SAVSTK = STKTOP less 2
    DCX H
    SHLD SAVSTK
    LXI D,ERR_OM
    JMP ERROR

;; Clears the variables, strings and the DATA pointer, to run from the program's start.
;;
;; Remarks: The text pointer before the first line is left in TEMP, and comes back in HL.
;;
;; Out:   HL = the text pointer (TEMP)
RUNC:
    LHLD TXTTAB
    DCX H                               ; before the first line

;; Clears the variables, arrays, strings, traps and ON ERROR state, makes every letter double precision, closes
;; the files, and resets the DATA pointer and the stack.
;;
;; Remarks: The Model 100's default type is double precision (8); Level II's is single. CLEARC_1 also clears the
;; ON COM, ON KEY and ON TIME$ traps (TRPINI) and resets RND's seed (RNDCLR). L_4E22 closes the files unless
;; D_FCA7 is negative, and D_FCA7 is cleared unless its bit 0 is set.
;;
;; In:    HL = the text pointer to hand back
;; Out:   HL = the text pointer (TEMP)
;; Entry: CLEARC_1 = with the text pointer already in TEMP
CLEARC:
    SHLD TEMP                           ; the text pointer to hand back

CLEARC_1:
    CALL TRPINI                         ; clear the traps
    MVI B,$1A                           ; one type for each letter, A to Z
    LXI H,DEFTBL

LOPDFT:
    MVI M,$08                           ; 8 = double precision
    INX H
    DCR B
    JNZ LOPDFT
    CALL RNDCLR                         ; reset RND's seed
    XRA A
    STA ONEFLG                          ; not in an ON ERROR handler
    MOV L,A
    MOV H,A
    SHLD ONELIN                         ; no ON ERROR GOTO line
    SHLD OLDTXT                         ; no statement to CONTinue at
    LHLD MEMSIZ
    SHLD FRETOP                         ; string space is empty
    CALL ST_RESTORE                     ; READ starts again at the first DATA
    LHLD VARTAB
    SHLD ARYTAB                         ; no simple variables
    SHLD STREND                         ; no arrays
    CALL L_4E22                         ; close the files
    LDA D_FCA7
    ANI $01
    JNZ STKINI
    STA D_FCA7

;; Resets the stack and the string temporaries, keeping the caller's return address.
;;
;; Remarks: The new stack starts at STKTOP with a zero word, so FNDFOR always stops at a non-FOR entry at its
;; bottom; SAVSTK, where an error resets the stack, is STKTOP less 2.
;;
;; In:    TEMP = the value to return in HL
;; Out:   HL = TEMP, A = 0
STKINI:
    POP B                               ; BC = the caller's return address
    LHLD STKTOP
    DCX H
    DCX H
    SHLD SAVSTK                         ; the stack an error recovers to
    INX H
    INX H

;; Sets the stack pointer to HL and finishes STKINI's reset.
;;
;; Remarks: It also ends output to the printer or a file, clears MBASIC's user function words (PRMLEN, NOFUNS,
;; PRMLN2, FUNACT, PRMSTK) and allows subscripts again.
;;
;; In:    HL = the new stack top, BC = the address to return to, TEMP = the value to return in HL
;; Out:   HL = TEMP, A = 0
STKERR:
    SPHL
    LXI H,TEMPST
    SHLD TEMPPT                         ; no string temporaries
    CALL FINLPT                         ; end any line on the printer
    CALL FINPRT                         ; output back to the screen
    XRA A
    MOV H,A
    MOV L,A
    SHLD PRMLEN
    STA NOFUNS
    SHLD PRMLN2
    SHLD FUNACT
    SHLD PRMSTK
    STA SUBFLG                          ; allow subscripts
    PUSH H                              ; the zero word at the stack's bottom
    PUSH B                              ; and the return address on the new stack

;; Loads HL from TEMP and returns.
;;
;; Out:   HL = TEMP
;; Keeps: A, BC, DE
GTMPRT:
    LHLD TEMP
    RET

;; Turns the trap whose state is at HL on: COM ON, KEY ON or TIME$ ON.
;;
;; Remarks: A trap's state is a byte: bit 0 = on, bit 1 = stopped, bit 2 = its event has happened. TRPCNT counts
;; the traps whose state is 5, on with an event, that NEWSTT must run; each routine here keeps it right with
;; interrupts off. The states are TRPTBL's: 3 bytes each, the state and the GOSUB's line, for COM, TIME$ and the
;; eight function keys.
;;
;; In:    HL = the trap's state
TRPON:
    DI
    MOV A,M
    ANI $04                             ; keep the event, clear the stop
    ORI $01                             ; on
    CMP M
    MOV M,A
    JZ TRPON_1                          ; no change
    ANI $04                             ; an event waiting: one more to run
    JNZ TRPINC

TRPON_1:
    EI
    RET

;; Turns the trap whose state is at HL off and forgets its event: COM OFF, KEY OFF or TIME$ OFF.
;;
;; In:    HL = the trap's state
TRPOFF:
    DI
    MOV A,M
    MVI M,$00                           ; off, without its event
    JMP TRPSTP_1

;; Stops the trap whose state is at HL: its event is kept but not run, COM STOP, KEY STOP or TIME$ STOP, and
;; while its GOSUB runs.
;;
;; In:    HL = the trap's state
;; Entry: TRPSTP_1 = counts down for the old state in A
TRPSTP:
    DI
    MOV A,M
    PUSH PSW
    ORI $02                             ; stopped
    MOV M,A
    POP PSW

TRPSTP_1:
    XRI $05                             ; was it 5, to run?
    JZ TRPDEC                           ; one fewer to run
    EI
    RET

;; Restarts a stopped trap, for RETURN from its GOSUB: counts it if its event happened meanwhile.
;;
;; In:    HL = the trap's state
TRPRST:
    DI
    MOV A,M
    ANI $05                             ; clear the stop
    CMP M
    MOV M,A
    JNZ TRPREQ_1                        ; changed: count it if it is now 5
    EI
    RET

;; Records the event of the trap whose state is at HL, if the trap is on: a function key or the clock's alarm.
;;
;; In:    HL = the trap's state
TRPREQ:
    DI
    MOV A,M
    ANI $01                             ; off: ignore the event
    JZ TRPREQ_2
    MOV A,M
    ORI $04                             ; the event
    CMP M
    JZ TRPREQ_2                         ; already recorded
    MOV M,A

TRPREQ_1:
    XRI $05                             ; now 5, to run?
    JZ TRPINC

TRPREQ_2:
    EI
    RET

;; Counts one more trap to run, and turns interrupts back on.
TRPINC:
    LDA TRPCNT
    INR A
    STA TRPCNT
    EI
    RET

;; Forgets the event of the trap whose state is at HL, as its GOSUB starts, counting one fewer to run.
;;
;; Remarks: The count down is right only for a state that was counted, 5, as TRPRUN's are.
;;
;; In:    HL = the trap's state
TRPACK:
    DI
    MOV A,M
    ANI $03                             ; clear the event
    CMP M
    MOV M,A
    JNZ TRPDEC                          ; changed: one fewer to run

TRPACK_1:
    EI
    RET

;; Counts one trap fewer to run, never below zero, and turns interrupts back on.
TRPDEC:
    LDA TRPCNT
    SUI $01
    JC TRPACK_1                         ; none to count down
    STA TRPCNT
    EI
    RET

;; Clears the ten traps' states and lines, the function keys' ON flags (KEYTRP) and TRPCNT.
;;
;; Out:   A = 0
TRPINI:
    LXI H,TRPTBL                        ; ten traps of 3 bytes: COM, TIME$, KEY 1 to 8
    MVI B,$0A
    XRA A

TRPINI_1:
    MOV M,A
    INX H
    MOV M,A
    INX H
    MOV M,A
    INX H
    DCR B
    JNZ TRPINI_1
    LXI H,KEYTRP                        ; the eight keys' ON flags
    MVI B,$08

TRPINI_2:
    MOV M,A
    INX H
    DCR B
    JNZ TRPINI_2
    STA TRPCNT
    RET

;; Runs ON COM's GOSUB, for NEWSTT when the serial port has received a character and the trap is on.
;;
;; Remarks: COM's state must be 1, on and not stopped; it has no event bit, since NEWSTT checks the port itself.
;;
;; In:    HL = the text
TRPCOM:
    MVI B,$02                           ; B = 2: COM's check
    .byte $11                           ; LXI D,$0106: skips the next two bytes

;; Runs the GOSUB of the first trap whose state is 5, TIME$'s then the function keys', for NEWSTT.
;;
;; Remarks: Nothing runs in an ON ERROR handler or in direct mode, or for a trap without a line. The trap is
;; stopped while its GOSUB runs, and RETURN restarts it (TRPRST).
;;
;; In:    HL = the text
TRPCHK:
    MVI B,$01                           ; B = 1: the keys' and the clock's
    LDA ONEFLG
    ORA A
    RNZ                                 ; none in an ON ERROR handler
    PUSH H
    LHLD CURLIN
    MOV A,H
    ANA L
    INR A                               ; zero in direct mode, line $FFFF
    JZ TRPCHK_3                         ; none in direct mode
    DCR B
    JNZ TRPCHK_4                        ; COM's check
    LXI H,TRPTBL+3                      ; TIME$'s state, then the keys'
    MVI B,$09                           ; nine traps

TRPCHK_1:
    MOV A,M
    CPI $05                             ; on with an event, not stopped?
    JZ TRPRUN

TRPCHK_2:
    INX H
    INX H
    INX H
    DCR B
    JNZ TRPCHK_1

TRPCHK_3:
    POP H
    RET

;; Starts a trap's GOSUB: forgets its event, stops it, and goes to TRPGOS with its line.
;;
;; In:    HL = the trap's state; on the stack, the text, then NEWSTT's return
TRPRUN:
    PUSH B
    INX H
    MOV E,M                             ; DE = the trap's line
    INX H
    MOV D,M
    DCX H
    DCX H
    MOV A,D
    ORA E                               ; no line
    POP B
    JZ TRPCHK_2
    PUSH D
    PUSH H
    CALL TRPACK                         ; forget the event
    CALL TRPSTP                         ; stop the trap while its GOSUB runs
    MVI C,$03                           ; room for the GOSUB entry
    CALL GETSTK
    POP B                               ; BC = the trap's state
    POP D                               ; DE = the line
    POP H                               ; HL = the text
    POP PSW                             ; drop NEWSTT's return
    JMP TRPGOS

TRPCHK_4:
    LXI H,TRPTBL                        ; COM's state
    MOV A,M
    DCR A                               ; 1: on, not stopped
    JZ TRPRUN
    POP H
    RET

;; RESTORE: points the DATA pointer at the start of the program, or at the line given.
;;
;; In:    HL = the text after RESTORE, zero = set if no line number follows
;; Out:   HL = the text after the statement
;; Errors: Undefined line for a line that doesn't exist
ST_RESTORE:
    XCHG                                ; keep the text pointer
    LHLD TXTTAB
    JZ BGNRST                           ; no line number: the program's start
    XCHG
    CALL LINGET                         ; DE = the line number
    PUSH H
    CALL FNDLIN                         ; BC = the line, carry = set if found
    MOV H,B
    MOV L,C
    POP D                               ; DE = the text pointer
    JNC ULERR                           ; no such line

;; Sets DATPTR to HL less 1, just before a line, and returns with the text pointer in HL.
;;
;; In:    HL = the line READ starts at, DE = the text pointer
;; Out:   HL = the text pointer, DE = the new DATPTR
;; Entry: RESFIN = sets DATPTR to HL itself, for READ's end
BGNRST:
    DCX H

RESFIN:
    SHLD DATPTR                         ; READ's end comes here too
    XCHG
    RET

;; STOP: stops the program with the Break message, ready for CONT.
;;
;; In:    zero = set at the end of the statement
ST_STOP:
    RNZ                                 ; STOP takes no argument
    INR A                               ; nonzero: the Break message
    JMP CONSTP

;; END: stops the program without a message, ending any ON ERROR handler and closing the files.
;;
;; In:    zero = set at the end of the statement
ST_END:
    RNZ                                 ; END takes no argument
    XRA A
    STA ONEFLG                          ; the ON ERROR handler ends
    PUSH PSW
    CZ L_4E22                           ; close the files
    POP PSW

;; Keeps the text pointer for CONT and frees the string temporaries, then stops the program, dropping the return to
;; NEWSTT.
;;
;; In:    HL = the text, zero = clear for the Break message
CONSTP:
    SHLD SAVTXT                         ; where CONT goes on
    LXI H,TEMPST
    SHLD TEMPPT                         ; drop the string temporaries
    .byte $21                           ; LXI H,$FFF6: skips the next two bytes

;; Stops the program with the Break message, dropping the return to NEWSTT.
STPEND:
    ORI $FF                             ; nonzero: the Break message
    POP B                               ; drop the return to NEWSTT

;; Stops the program, remembering the line and statement for CONT unless in direct mode.
;;
;; In:    A = nonzero for the Break message; flags from it, SAVTXT = the statement CONT goes on at
ENDCON:
    LHLD CURLIN
    PUSH H
    PUSH PSW                            ; keep the message flag
    MOV A,L
    ANA H
    INR A                               ; zero in direct mode, line $FFFF
    JZ DIRIS                            ; a direct line can't be continued
    SHLD OLDLIN                         ; the line for CONT
    LHLD SAVTXT
    SHLD OLDTXT                         ; and the statement

;; Ends a stop: prints Break in the stopped line if the stacked flags are nonzero, else returns to Ok.
;;
;; Remarks: The stack holds the flags from ENDCON, then CURLIN for ERRFIN.
DIRIS:
    CALL FINLPT                         ; end any line on the printer
    CALL CRDONZ                         ; a new line, unless at a line's start
    POP PSW
    LXI H,BRKTXT
    JNZ ERRFIN                          ; nonzero: Break in the stopped line
    JMP STPRDY                          ; END: straight to Ok

;; CONT: goes on at the statement where the program stopped.
;;
;; Out:   HL = the text to go on at, CURLIN = its line
;; Errors: Can't continue when there is none
ST_CONT:
    LHLD OLDTXT
    MOV A,H
    ORA L                               ; zero: nothing to continue
    LXI D,ERR_CN
    JZ ERROR
    XCHG
    LHLD OLDLIN                         ; back in the line that stopped
    SHLD CURLIN
    XCHG
    RET

    JMP FCERR                           ; nothing reaches it

;; Tests whether the character at HL, or in A at ISLET2, is a capital letter.
;;
;; In:    HL = the character (ISLET)
;; Out:   A = the character, carry = set if it is not a letter
;; Entry: ISLET2 = with the character in A
;; Keeps: BC, DE, HL
ISLET:
    MOV A,M

ISLET2:
    CPI 'A'
    RC
    CPI 'Z'+1
    CMC                                 ; carry = set if not a letter
    RET

;; CLEAR [string space[, high memory]]: clears the variables, and can set the string space's size and the top
;; of BASIC's memory.
;;
;; Remarks: The high memory must be from $8000 to $F5F0. The file buffers, 267 bytes for each of MAXFIL+1 files, are
;; below it; string space is below them, and the stack below string space, with more than 160 bytes between the
;; program's end and the stack. Without arguments it only clears (CLEARC). L_2262 first deletes the text at D_F9A5,
;; up to its end mark ($1A), through MASDEL; L_7F2B lays the file buffers out again below HIMEM, setting MEMSIZ
;; (their start less 2), STKTOP and the stack from them, with another room check.
;;
;; In:    HL = the text after CLEAR
;; Errors: Illegal function call for a high memory out of range, Out of memory for no room, Syntax error
ST_CLEAR:
    PUSH H
    CALL L_2262                         ; delete the text at D_F9A5
    POP H
    DCX H
    RST 2                               ; CHRGTR
    JZ CLEARC                           ; no arguments: just clear
    RST 7
    .byte $00                           ; the hook's offset in the table at $FADA
    CALL INTID2                         ; DE = the string space's size
    DCX H
    RST 2
    PUSH H
    LHLD HIMEM                          ; BC = HIMEM, kept
    MOV B,H
    MOV C,L
    LHLD MEMSIZ                         ; HL = the strings' top, for now
    JZ ST_CLEAR_2                       ; no high memory given
    POP H
    RST 1
    .byte ','                           ; SYNCHR
    PUSH D
    CALL FRMQNT                         ; DE = the high memory
    DCX H
    RST 2
    JNZ SNERR                           ; nothing may follow
    XTHL
    XCHG                                ; HL = the high memory, DE = the size
    MOV A,H
    ANA A
    JP FCERR                            ; below $8000
    PUSH D
    LXI D,$F5F1                         ; $F5F1 and above
    RST 3
    JNC FCERR
    POP D
    PUSH H
    LXI B,$FEF5                         ; -267: a file buffer
    LDA MAXFIL                          ; one for each file, and file 0

ST_CLEAR_1:
    DAD B
    DCR A
    JP ST_CLEAR_1
    POP B                               ; BC = the new HIMEM
    DCX H                               ; HL = the strings' top, for now

;; Sets STKTOP to the strings' top less their size, checks the room, and clears.
;;
;; In:    HL = the strings' top, DE = their size, BC = the new HIMEM; on the stack, the text
ST_CLEAR_2:
    MOV A,L
    SUB E                               ; DE = the strings' top less their size
    MOV E,A
    MOV A,H
    SBB D
    MOV D,A
    JC OMERR                            ; bigger than the memory
    PUSH H
    LHLD VARTAB                         ; the variables' start
    PUSH B
    LXI B,$00A0                         ; more than 160 bytes for the stack
    DAD B
    POP B
    RST 3
    JNC OMERR                           ; no room
    XCHG
    SHLD STKTOP                         ; the stack's top, below string space
    MOV H,B
    MOV L,C
    SHLD HIMEM                          ; the top of BASIC's memory
    POP H
    SHLD MEMSIZ                         ; until L_7F2B sets it
    POP H                               ; HL = the text
    CALL CLEARC
    LDA MAXFIL
    CALL L_7F2B                         ; lay the file buffers out
    LHLD TEMP
    JMP NEWSTT

;; NEXT: steps the loop variable, and loops back to the FOR unless it has passed its limit.
;;
;; Remarks: Each variable of a comma list is stepped in turn. Without a variable, the innermost FOR is stepped. The
;; FOR entry is ST_FOR's: the sign of the STEP, the type less 3, then padding (8 bytes for a single, 12 for an
;; integer, none for a double), the STEP and the limit in the type's size, the FOR's line and its text pointer.
;;
;; In:    HL = the text after NEXT, zero = set if no variable follows
;; Errors: NEXT without FOR, Overflow for a variable that leaves its type's range, and PTRGET's errors
ST_NEXT:
    LXI D,$0000                         ; no variable: any FOR matches

;; Steps the loop variable in DE, or the innermost one, and loops or drops the FOR entry.
;;
;; In:    HL = the text, DE = the variable or 0, zero = set if no variable follows
NEXTC:
    CNZ PTRGET                          ; DE = the named variable
    SHLD TEMP                           ; the text after it, for LOOPDN
    CALL FNDFOR                         ; HL = the variable's FOR entry
    JNZ NFERR
    SPHL                                ; drop the inner FOR entries
    PUSH D                              ; the variable
    MOV A,M                             ; the sign of the STEP
    PUSH PSW
    INX H
    PUSH D
    MOV A,M                             ; the type less 3: negative for an integer
    INX H
    ORA A
    JM INTNXT
    DCR A                               ; a single?
    JNZ NEXTC_1
    LXI B,$0008                         ; its 8 bytes of padding
    DAD B

;; Steps a single or double loop variable: the STEP into the FAC, added to the variable, then compared with
;; the limit.
NEXTC_1:
    ADI $04                             ; A = the type: 4 or 8
    STA VALTYP
    CALL VMOVFM                         ; FAC = the STEP
    XCHG
    XTHL                                ; keep the entry pointer, HL = the variable
    PUSH H
    RST 5                               ; GETYPE: carry clear for a double
    JNC DBLNXT
    CALL MOVRMN                         ; BCDE = the variable
    CALL FADD                           ; FAC = the variable plus the STEP
    POP H
    CALL MOVMF                          ; store it in the variable
    POP H                               ; the entry, at the limit
    CALL MOVRM                          ; BCDE = the limit
    PUSH H
    CALL FCOMP                          ; A = the sign of the variable less the limit
    JMP FINNXT

;; Steps an integer loop variable, giving Overflow if it leaves the integer range, and compares it with the
;; limit.
INTNXT:
    LXI B,$000C                         ; skip the padding
    DAD B
    MOV C,M                             ; BC = the STEP
    INX H
    MOV B,M
    INX H
    XTHL                                ; keep the entry pointer, HL = the variable
    MOV E,M                             ; DE = its value
    INX H
    MOV D,M
    PUSH H
    MOV L,C
    MOV H,B
    CALL IADD                           ; IADD: HL = the variable plus the STEP
    LDA VALTYP                          ; single after an overflow
    CPI $02
    JNZ OVERR
    XCHG                                ; DE = the new value
    POP H
    MOV M,D                             ; store it
    DCX H
    MOV M,E
    POP H                               ; the entry, at the limit
    PUSH D
    MOV E,M                             ; DE = the limit
    INX H
    MOV D,M
    INX H
    XTHL                                ; keep the entry pointer, HL = the value
    CALL ICOMP                          ; ICOMP: A = the sign of the value less the limit

;; Ends the loop if the variable has passed its limit, else goes on after the FOR statement.
;;
;; In:    A = the sign of the variable less the limit; on the stack, the entry past the limit, then the STEP's sign
FINNXT:
    POP H                               ; HL = the entry past the limit
    POP B                               ; B = the sign of the STEP
    SUB B                               ; zero when it has passed the limit; never for STEP 0
    CALL MOVRM                          ; DE = the FOR's line, BC = its text pointer
    JZ LOOPDN                           ; the loop is done
    XCHG
    SHLD CURLIN                         ; back in the FOR's line
    MOV L,C                             ; HL = the text after the FOR
    MOV H,B
    JMP PUTFID                          ; stack the FOR's token again, and go on

;; Steps a double precision loop variable and compares it with the limit.
DBLNXT:
    CALL DADDV                          ; FAC = the variable plus the STEP
    POP H
    CALL VMOVMF                         ; store it in the variable
    POP H                               ; the entry, at the limit
    CALL VMOVAM                         ; ARG = the limit
    PUSH D                              ; the entry past the limit
    CALL XDCOMP                         ; A = the sign of the variable less the limit
    JMP FINNXT

;; Drops the finished FOR entry and runs the next statement, or steps the next variable after a comma.
;;
;; In:    HL = the stack past the entry
LOOPDN:
    SPHL                                ; drop the FOR entry
    SHLD SAVSTK                         ; the stack an error recovers to
    XCHG
    LHLD TEMP                           ; HL = the text after the variable
    MOV A,M
    CPI ','                             ; another variable?
    JNZ NEWSTT
    RST 2                               ; CHRGTR
    CALL NEXTC                          ; never returns: the call is for FNDFOR's sake

;; Tests whether input or output is going to a file.
;;
;; Out:   zero = clear if it is, PTRFIL being nonzero
;; Uses:  A
;; Keeps: BC, DE, HL
ISFLIO:
    PUSH H
    LHLD PTRFIL
    MOV A,H
    ORA L
    POP H
    RET
