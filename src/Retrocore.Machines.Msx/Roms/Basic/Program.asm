; retrocore: style=strict

;; The program's state: memory, NEW, CLEAR, the traps of events, STOP, CONT, SWAP, ERASE, and NEXT.
;; Moves a block of memory up, after a check that there is room for it.
;;
;; In: HL = the new address of the block's last byte, BC = its present address, DE = the block's start
;; Out: BC = the block's new start, HL = DE
;; Errors: Out of memory
;; Also: BLTU (GWBAS)
.proc MoveBlockUpChecked
    CALL CheckMemoryRoom
.endproc
;; Moves a block of memory up, from its end down.
;;
;; In: HL = the new address of the block's last byte, BC = its present address, DE = the block's start
;; Out: BC = the block's new start, HL = DE
;; Also: BLTUC (GWBAS)
.proc MoveBlockUp
    PUSH BC
    EX [SP],HL
    POP BC
    NextByte:
    RST $20                             ; the start?
    LD A,[HL]
    LD [BC],A
    RET Z
    DEC BC
    DEC HL
    JR NextByte
.endproc

;; Checks that there is room for 2 * C bytes more in the arrays, or on the stack.
;;
;; In: C = the number of words
;; Out: B = 0
;; Errors: Out of memory
;; Keeps: DE, HL
;; Also: GETSTK (GWBAS)
.proc CheckStackRoom
    PUSH HL
    LD HL,[ArraysEnd]                   ; the end of what is in use
    LD B,0
    ADD HL,BC
    ADD HL,BC                           ; HL = that plus the words
    .byte $3E                           ; LD A,n: skips the next byte
.endproc

;; Checks that an address is at least 120 bytes below the stack, or 160 on the NMS 8250.
;;
;; In: HL = the address
;; Errors: Out of memory
;; Keeps: BC, DE, HL
.proc CheckMemoryRoom
    PUSH HL
    .if MODEL = MODEL_NMS8250
    LD A,<-160
    .else
    LD A,<-120                          ; HL = -120 less the address
    .endif
    SUB L
    LD L,A
    LD A,>-120
    SBC A,H
    LD H,A
    JR C,OutOfMemoryError
    ADD HL,SP                           ; carry when the stack is clear of it
    POP HL
    RET C
.endproc

;; Reports Out of memory, with the program's links rebuilt and every FOR and GOSUB dropped.
;;
;; Entry: Report = reports the error only
;; Also: OMERR (GWBAS)
.proc OutOfMemoryError
    CALL LinkProgram                    ; rebuild the program's links
    LD HL,[StackTop]
    DEC HL                              ; room for the zero word at the bottom
    DEC HL
    LD [SavedStack],HL                  ; where the stack restarts after the error

    ;; Also: OMERRR (GWBAS)
    Report:
    LD DE,ERROR_OUT_OF_MEMORY
    JP ReportError
.endproc

;; The NEW statement: erases the program and clears all variables.
;;
;; In: zero = set at the end of the statement
;; Also: SCRATH (GWBAS)
.proc NewStatement
    RET NZ                              ; anything after it is a syntax error
.endproc

;; Erases the program and clears all variables, for <NewStatement> and the statements that load a program.
;;
;; Out: HL = <ProgramStart>-1, A = 0
;; Also: SCRTCH (GWBAS)
.proc EraseProgram
    LD HL,[ProgramStart]
    CALL TroffStatement                 ; trace off, and A = 0
    LD [AutoFlag],A                     ; AUTO off
    LD [LinesArePointers],A             ; no line numbers are pointers
    LD [HL],A                           ; a zero link: the program is empty
    INC HL
    LD [HL],A
    INC HL
    LD [VariablesStart],HL              ; the variables start right after it
.endproc

;; Clears the variables, strings and DATA pointer, and resets the stack, to run from the program's start.
;;
;; Out: HL = <ProgramStart>-1, the text pointer before the first line, A = 0
;; Also: RUNC (GWBAS)
.proc ResetProgramState
    CALL HookClearForRun
    LD HL,[ProgramStart]
    DEC HL                              ; just before the first line
.endproc

;; Clears the variables, arrays and strings, the traps and the DATA pointer, closes the files, and resets the stack.
;;
;; It goes on into <ResetStack>, which replaces the caller's stack.
;;
;; In: HL = the text pointer to hand back
;; Out: HL = the same text pointer, A = 0
;; Also: CLEARC (GWBAS)
.proc ClearVariables
    CALL HookClearVariables
    LD [Scratch],HL                     ; what SetStack gives back
    KeepPointer:
    CALL ClearTraps
    LD B,26                             ; one type for each letter, A to Z
    LD HL,DefaultTypes
    CALL HookDefaultTypes
    NextLetter:
    LD [HL],8                           ; double precision
    INC HL
    DJNZ NextLetter
    CALL InitializeRandom               ; reset RND's seed
    XOR A
    LD [InErrorHandler],A               ; not inside an error trap
    LD L,A
    LD H,A
    LD [OnErrorLine],HL                 ; no ON ERROR GOTO line
    LD [OldText],HL                     ; nothing to CONTinue
    LD HL,[MemoryTop]
    LD [StringsBottom],HL
    CALL RestoreStatement               ; the DATA pointer to the program's start
    LD HL,[VariablesStart]              ; no variables
    LD [ArraysStart],HL
    LD [ArraysEnd],HL                   ; no arrays
    CALL CloseAllFiles                  ; close the files
    LD A,[LoadFlags]                    ; keep the flags while a program loads
    AND $01
    JR NZ,ResetStack
    LD [LoadFlags],A
.endproc

;; Resets the stack, dropping what FOR and GOSUB keep there, and the string temporaries.
;;
;; It also ends output to the printer or a file, frees the user functions' parameters and allows subscripts again. The
;; new stack starts with a zero word, so a search for a FOR always stops at its bottom.
;;
;; In: Scratch = the value to return in HL
;; Out: HL = <Scratch>, A = 0
;; Also: STKINI (GWBAS)
.proc ResetStack
    POP BC                              ; BC = the caller's return address
    LD HL,[StackTop]
    DEC HL                              ; room for the zero word
    DEC HL
    LD [SavedStack],HL                  ; the stack an error recovers to
    INC HL
    INC HL
.endproc

;; Sets the stack pointer to HL and finishes <ResetStack>'s reset.
;;
;; In: HL = the new stack top, BC = the address to return to, Scratch = the value to return in HL
;; Out: HL = <Scratch>, A = 0
;; Also: STKERR (GWBAS)
.proc SetStack
    CALL HookResetStack
    LD SP,HL
    LD HL,TemporaryDescriptors
    LD [TemporaryPointer],HL            ; no string temporaries
    CALL FinishPrinter                  ; end any line on the printer
    CALL EndPrint                       ; output back to the screen
    XOR A
    LD H,A
    LD L,A
    LD [ParametersLength],HL            ; no active parameters
    LD [InFunction],A                   ; no user function active
    LD [NewParametersLength],HL         ; no parameters being built
    LD [FunctionDepth],HL               ; no functions active
    LD [ParameterChain],HL              ; no parameter blocks on the stack
    LD [SubscriptFlag],A                ; allow subscripts
    PUSH HL                             ; the zero word at the bottom of the stack
    PUSH BC                             ; and the return address on the new stack
.endproc

;; Loads HL from <Scratch> and returns.
;;
;; Out: HL = <Scratch>
;; Keeps: AF, BC, DE
;; Also: GTMPRT (GWBAS)
.proc LoadWorkAndReturn
    LD HL,[Scratch]
    RET
.endproc

;; Turns the trap whose state is at HL on, for a statement such as KEY(1) ON.
;;
;; A trap's state is a byte: bit 0 = on, bit 1 = stopped, bit 2 = its event has happened. <EventsWaiting> counts the
;; traps whose state is 5, on with an event, that <NextStatement> must run; each routine here keeps it right with
;; interrupts off.
;;
;; In: HL = the trap's state
.proc TrapOn
    DI
    LD A,[HL]
    AND $04                             ; keep the event, clear the stop
    OR $01                              ; on
    CP [HL]
    LD [HL],A
    JR Z,Finish                         ; no change
    AND $04                             ; an event is waiting: one more to run
    JR NZ,CountTrap
    Finish:
    EI
    RET
.endproc

;; Turns the trap whose state is at HL off and forgets its event.
;;
;; In: HL = the trap's state
.proc TrapOff
    DI
    LD A,[HL]
    LD [HL],0                           ; off, without its event
    JR TrapStop::CheckWaiting
.endproc

;; Stops the trap whose state is at HL: its event is kept but not run.
;;
;; In: HL = the trap's state
;; Entry: CheckWaiting = counts one fewer to run if the state in A was 5
.proc TrapStop
    DI
    LD A,[HL]
    PUSH AF
    OR $02                              ; stopped
    LD [HL],A
    POP AF
    CheckWaiting:
    XOR $05                             ; was it 5, to run?
    JR Z,UncountTrap                    ; one fewer to run
    EI
    RET
.endproc

;; Restarts a stopped trap, for RETURN from its GOSUB: counts it if its event happened meanwhile.
;;
;; In: HL = the trap's state
.proc TrapResume
    DI
    LD A,[HL]
    AND $05                             ; clear the stop
    CP [HL]
    LD [HL],A
    JR NZ,Changed                       ; changed: count it if it is now 5
    EI
    RET
    Changed:
    XOR $05                             ; now 5, to run?
    JR Z,CountTrap
    EI
    RET
    DI                                  ; nothing comes here
.endproc

;; Counts one more trap to run, and turns interrupts back on.
.proc CountTrap
    LD A,[EventsWaiting]
    INC A
    LD [EventsWaiting],A
    EI
    RET
.endproc

;; Forgets the event of the trap whose state is at HL, as its GOSUB starts, counting one fewer to run.
;;
;; The count down is right only for a state that was counted, 5, as <RunTrap>'s are.
;;
;; In: HL = the trap's state
.proc AcknowledgeTrap
    DI
    LD A,[HL]
    AND $03                             ; clear the event
    CP [HL]
    LD [HL],A
    JR NZ,UncountTrap                   ; changed: one fewer to run
    Finish:
    EI
    RET
.endproc

;; Counts one trap fewer to run, never below zero, and turns interrupts back on.
.proc UncountTrap
    LD A,[EventsWaiting]
    SUB 1
    JR C,AcknowledgeTrap::Finish        ; none to count down
    LD [EventsWaiting],A
    EI
    RET
.endproc

;; Clears all the traps, the function keys' flags in <FunctionKeyTraps> and <EventsWaiting>.
;;
;; Out: A = 0
.proc ClearTraps
    LD HL,KeyTraps
    LD B,26
    XOR A
    NextTrap:
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    DJNZ NextTrap
    LD HL,FunctionKeyTraps
    LD B,10
    NextKey:
    LD [HL],A
    INC HL
    DJNZ NextKey
    LD [EventsWaiting],A
    RET
.endproc

;; Runs the first trap that is on and has an event, for <NextStatement>, in a program but not in an error's routine.
;;
;; In: HL = the text
;; Keeps: HL
.proc RunWaitingTrap
    LD A,[InErrorHandler]
    OR A
    RET NZ                              ; none in ON ERROR's routine
    PUSH HL
    LD HL,[CurrentLine]
    LD A,H
    AND L
    INC A                               ; zero in direct mode, line $FFFF
    JR Z,Finish                         ; none in direct mode
    LD HL,KeyTraps
    LD B,26
    CheckTrap:
    LD A,[HL]
    CP 5                                ; on with an event, not stopped?
    JR Z,RunTrap
    NextTrap:
    INC HL
    INC HL
    INC HL
    DJNZ CheckTrap
    Finish:
    POP HL
    RET
.endproc

;; Starts a trap's GOSUB: forgets its event, stops it, and goes to <GosubTrap> with its line.
;;
;; In: HL = the trap's state; on the stack, the text, then <NextStatement>'s return
.proc RunTrap
    PUSH BC
    INC HL
    LD E,[HL]                           ; DE = the trap's line
    INC HL
    LD D,[HL]
    DEC HL
    DEC HL
    LD A,D
    OR E                                ; without a line, it goes on looking
    POP BC
    JR Z,RunWaitingTrap::NextTrap
    PUSH DE
    PUSH HL
    CALL AcknowledgeTrap                ; forget the event
    CALL TrapStop                       ; stop the trap while its GOSUB runs
    LD C,3                              ; room for the GOSUB entry
    CALL CheckStackRoom
    POP BC                              ; BC = the trap

    POP DE                              ; DE = the line
    POP HL                              ; HL = the text
    EX [SP],HL                          ; drop the return address
    POP HL
    JP GosubTrap
.endproc

;; Runs RESTORE: points the DATA pointer at the start of the program, or at the given line.
;;
;; In: HL = the text after RESTORE, zero = set if no line number follows
;; Out: HL = the text after the statement
;; Errors: Undefined line number if the line does not exist
;; Also: RESTORE (GWBAS)
.proc RestoreStatement
    EX DE,HL                            ; keep the text pointer
    LD HL,[ProgramStart]
    JR Z,StartDataAtLine
    EX DE,HL
    CALL ReadLineNumber                 ; DE = the line number
    PUSH HL
    CALL FindLine                       ; BC = the line, carry = set if found
    LD H,B
    LD L,C
    POP DE                              ; DE = the text pointer
    JP NC,UndefinedLine                 ; no such line
.endproc

;; Sets <DataText> to HL-1, just before a line, and returns with the text pointer in HL.
;;
;; In: HL = the line `READ` starts at, DE = the text pointer
;; Out: HL = the text pointer, DE = the new <DataText>
;; Entry: SetPointer = sets <DataText> to HL itself, for `READ`'s end
;; Also: BGNRST (GWBAS)
.proc StartDataAtLine
    DEC HL

    ;; Also: RESFIN (GWBAS)
    SetPointer:
    LD [DataText],HL                    ; the end of READ comes here too
    EX DE,HL
    RET
.endproc

;; The STOP statement: stops the program with a message, or sets the trap of the STOP key.
;;
;; In: HL = the text after STOP, zero = set at the end of the statement
;; Entry: Break = stops the program, for the STOP key, with zero set
.proc StopStatement
    JP NZ,StopTrapStatement             ; STOP ON, OFF or STOP
    Break:
    RET NZ
    INC A                               ; not 0: print the message
    JR StopProgram
.endproc

;; Runs END: closes the files and stops the program without a message.
;;
;; In: zero = set at the end of the statement
;; Also: ENDST (GWBAS)
.proc EndStatement
    RET NZ                              ; END takes no argument
    XOR A
    LD [InErrorHandler],A               ; no error's routine
    PUSH AF
    CALL Z,CloseAllFiles                ; close the files
    POP AF                              ; zero again: no message
.endproc

;; Saves the text pointer for CONT, frees the string temporaries and stops the program.
;;
;; In: HL = the text pointer, zero = clear to print the message
;; Entry: AtInput = stops at INPUT, with the message and <SavedText> as it is
;; Also: CONSTP (GWBAS)
.proc StopProgram
    LD [SavedText],HL                   ; where CONT resumes
    LD HL,TemporaryDescriptors
    LD [TemporaryPointer],HL            ; discard the string temporaries
    .byte $21                           ; LD HL,nn: skips the next two bytes
    AtInput:
    OR $FF                              ; not 0: print the message
    POP BC                              ; drop the return address to NextStatement
.endproc

;; Stops the program, remembering the line and statement for CONT unless in direct mode, and goes to Ready.
;;
;; In: CurrentLine = the line, SavedText = the statement, zero = clear to print Break in the line
;; Also: ENDCON (GWBAS)
.proc FinishStop
    LD HL,[CurrentLine]
    PUSH HL                             ; the line
    PUSH AF                             ; and whether to print it
    LD A,L
    AND H
    INC A                               ; line 65535 is direct mode
    JR Z,ShowMessage
    LD [OldLine],HL                     ; the line for CONT to resume in
    LD HL,[SavedText]
    LD [OldText],HL                     ; and the statement

    ;; Ends a stop: prints Break in the stopped line if the stacked flags are nonzero, else returns to Ok.
    ;;
    ;; The stack holds the flags from <FinishStop>, then <CurrentLine> for <ReportMessage>.
    ShowMessage:
    CALL FinishPrinter                  ; end any line on the printer
    CALL StartNewLine                   ; start a new line if the cursor is not at its start
    POP AF
    LD HL,BreakMessage
    JP NZ,ReportOrTrap::Show            ; "Break in" the line, then Ready
    JP ShowReady
.endproc

;; Runs CONT: resumes the program at the statement where it stopped, or gives a Can't continue error.
;;
;; Out: HL = the statement to resume at, CurrentLine = its line
;; Errors: Can't continue if nothing stopped, or the program was changed
;; Also: CONT (GWBAS)
.proc ContStatement
    LD HL,[OldText]                     ; zero: nothing to continue
    LD A,H
    OR L
    LD DE,ERROR_CANT_CONTINUE
    JP Z,ReportError
    LD DE,[OldLine]
    LD [CurrentLine],DE
    RET
.endproc

;; The TRON statement: turns the trace of line numbers on.
.proc TronStatement
    .byte $3E                           ; LD A,n: with the next byte, A isn't 0
.endproc

;; The TROFF statement: turns the trace of line numbers off.
;; Out: A = 0
.proc TroffStatement
    XOR A
    LD [TraceFlag],A
    RET
.endproc

;; Runs SWAP: exchanges the values of two variables of the same type.
;;
;; In: HL = the text after SWAP
;; Out: HL = the text after the second variable
;; Errors: Type mismatch if the types differ; Illegal function call if the second is a new simple
;;   variable, since making it moves the arrays
;; Also: SWAP (GWBAS)
.proc SwapStatement
    CALL FindVariable                   ; DE = the first variable's value
    PUSH DE
    PUSH HL
    LD HL,SwapValue
    CALL CopyNumber                     ; SwapValue = the first value
    LD HL,[ArraysStart]                 ; to notice the variables moving
    EX [SP],HL
    RST $28                             ; TestValueType
    PUSH AF                             ; keep the first value's type
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL FindVariable                   ; DE = the second variable's value
    POP AF
    LD B,A
    RST $28                             ; the second value's type
    CP B
    JP NZ,TypeMismatchError
    EX [SP],HL                          ; HL = the old ArraysStart, keep the text pointer
    EX DE,HL
    PUSH HL                             ; the second value
    LD HL,[ArraysStart]
    RST $20                             ; CompareHlDe
    JR NZ,ToIllegalFunctionCall
    POP DE
    POP HL
    EX [SP],HL                          ; HL = the first value, keep the text pointer
    PUSH DE
    CALL CopyNumber                     ; the second value into the first
    POP HL
    LD DE,SwapValue
    CALL CopyNumber                     ; the first value into the second
    POP HL
    RET
.endproc

;; Gives an Illegal function call error.
;; Also: GFCERR (GWBAS)
.proc ToIllegalFunctionCall
    JP IllegalFunctionCall
.endproc

;; The ERASE statement: deletes the named arrays, moving the arrays above each one down.
;;
;; In: HL = the text after ERASE
;; Out: HL = the text after the last array
;; Errors: Illegal function call if there is no such array
;; Also: ERASE (GWBAS)
.proc EraseStatement
    LD A,1
    LD [SubscriptFlag],A                ; FindVariable looks for an array
    CALL FindVariable                   ; BC = the number of dimensions, DE = the length from there
    PUSH HL
    LD [SubscriptFlag],A                ; A = 0 again
    LD H,B
    LD L,C                              ; HL = the number of dimensions
    DEC BC                              ; back over the length, the name and the type
    DEC BC
    DEC BC
    DEC BC
    DEC BC
    ADD HL,DE                           ; HL = the end of the array
    EX DE,HL
    LD HL,[ArraysEnd]

    ;; Moves the arrays from DE to <ArraysEnd> down to BC, over the erased array.
    ;; Also: ERSLOP (GWBAS)
    MoveDown:
    RST $20                             ; CompareHlDe
    LD A,[DE]
    LD [BC],A
    INC DE
    INC BC
    JR NZ,MoveDown
    DEC BC
    LD H,B
    LD L,C
    LD [ArraysEnd],HL                   ; the arrays end lower now
    POP HL
    LD A,[HL]
    CP ','                              ; another array after a comma?
    RET NZ
    RST $10                             ; GetNextCharacter
    JR EraseStatement
.endproc

;; Pops AF and HL and returns.
;; Also: POPAHT (GWBAS)
.proc PopAfHl
    POP AF
    POP HL
    RET
.endproc

;; Tests whether the character at HL is a letter.
;;
;; In: HL = the character
;; Out: A = the character, carry = clear for a letter
;; Keeps: BC, DE, HL
;; Also: ISLET (GWBAS)
.proc IsTextLetter
    LD A,[HL]
.endproc

;; Tests whether A is a letter.
;;
;; In: A = the character
;; Out: carry = clear for a letter
;; Keeps: A, BC, DE, HL
;; Also: ISLET2 (GWBAS)
.proc IsLetter
    CP 'A'                              ; below A
    RET C
    CP '['                              ; above Z: carry clear, then set
    CCF
    RET
.endproc

;; The CLEAR statement: clears the variables, and sets the size of the string space and the top of BASIC's memory.
;;
;; In: HL = the text after CLEAR, zero = set at the end of the statement
;; Errors: Syntax error, Illegal function call for a top below $8000 or in the work area, Out of memory
.proc ClearStatement
    JP Z,ClearVariables
    CALL EvaluateIndex                  ; DE = the size of the string space
    DEC HL
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD HL,[HighMemory]                  ; BC = the top as it is
    LD B,H
    LD C,L
    LD HL,[MemoryTop]
    JR Z,SetSizes                       ; no high memory given
    POP HL
    RST $08                             ; CheckNextCharacter
    .byte ','
    PUSH DE
    CALL EvaluateAddress                ; DE = the high memory
    DEC HL
    RST $10                             ; GetNextCharacter
    JP NZ,SyntaxError                   ; nothing may follow
    EX [SP],HL
    EX DE,HL                            ; HL = the high memory, DE = the size
    LD A,H
    AND A
    JP P,IllegalFunctionCall            ; it must be in the upper half
    PUSH DE
    LD DE,$F381                         ; and no higher than $F380, where the work area starts
    RST $20                             ; CompareHlDe
    JP NC,IllegalFunctionCall
    POP DE
    PUSH HL
    LD BC,-FILE_SPACE & $FFFF           ; make room for each file, and for file 0
    LD A,[LastFile]                     ; one for each file, and file 0
    Loop:
    ADD HL,BC
    DEC A
    .if MODEL < MODEL_NMS8250
    JP P,Loop
    .else
    JP NextClearFile
    HaveTop:
    .endif
    POP BC                              ; BC = the new HighMemory
    DEC HL                              ; HL = the top of the strings
    SetSizes:
    LD A,L
    SUB E                               ; DE = the bottom of the strings
    LD E,A
    LD A,H
    SBC A,D
    LD D,A
    JP C,OutOfMemoryError               ; bigger than the memory
    PUSH HL
    LD HL,[VariablesStart]
    PUSH BC
    LD BC,160                           ; 160 bytes for the stack, and more
    ADD HL,BC
    POP BC
    RST $20                             ; CompareHlDe
    JP NC,OutOfMemoryError              ; no room
    EX DE,HL
    LD [StackTop],HL                    ; the stack is below the strings
    LD H,B
    LD L,C
    LD [HighMemory],HL                  ; the top of BASIC's memory
    POP HL
    LD [MemoryTop],HL
    POP HL                              ; HL = the text
    CALL ClearVariables
    LD A,[LastFile]
    CALL MakeFileBlocks                 ; lay the files out again
    LD HL,[Scratch]
    JP NextStatement
.endproc

;; Subtracts DE from HL into DE. Nothing uses it.
;;
;; In: HL, DE = the numbers
;; Out: DE = HL-DE, carry = set if DE was greater
;; Keeps: BC, HL
;; Also: SUBDE (GWBAS)
.proc SubtractDeFromHl
    LD A,L
    SUB E
    LD E,A
    LD A,H
    SBC A,D
    LD D,A
    RET
.endproc

;; The NEXT statement: steps the loop variable, and loops back to the FOR unless it has passed its limit.
;;
;; Each variable of a list is stepped in turn. Without a variable, the innermost FOR is stepped. A FOR keeps on the
;; stack its token, the variable's address, the sign of the STEP, a byte for the type, padding (8 bytes for a single, 12
;; for an integer, none for a double), the STEP and the limit, the FOR's line and its text pointer.
;;
;; In: HL = the text after NEXT, zero = set if no variable follows
;; Errors: NEXT without FOR, Overflow for a variable that leaves its type's range, and <FindVariable>'s errors
.proc NextLoopStatement
    LD DE,0                             ; no variable: any FOR matches
.endproc

;; Steps the loop variable in DE, or the innermost one, and loops or drops the FOR.
;;
;; In: HL = the text, DE = 0 for the innermost, zero = set if no variable follows
.proc StepLoop
    CALL NZ,FindVariable                ; DE = the named variable
    LD [Scratch],HL                     ; the text after it, for FinishLoop
    CALL FindFor                        ; HL = the variable's FOR entry
    JP NZ,NextWithoutForError
    LD SP,HL                            ; discard the inner FOR and GOSUB entries
    PUSH DE                             ; the variable
    LD A,[HL]                           ; the sign of the STEP
    PUSH AF
    INC HL
    PUSH DE
    LD A,[HL]                           ; negative for an integer
    INC HL
    OR A
    JP M,StepIntegerLoop
    DEC A                               ; a single?
    JR NZ,HavePlace
    LD BC,8                             ; its 8 bytes of padding
    ADD HL,BC
    HavePlace:
    ADD A,4                             ; A = the type: 4 or 8
    LD [ValueType],A
    CALL LoadNumber                     ; Accumulator = the STEP
    EX DE,HL
    EX [SP],HL                          ; keep the entry pointer, HL = the variable
    PUSH HL
    RST $28                             ; carry clear for a double
    JR NC,StepFloatLoop
    CALL LoadCbed                       ; CBED = the variable
    CALL AddSingle                      ; Accumulator = the variable plus the STEP
    POP HL
    CALL StoreSingle                    ; store it in the variable
    POP HL                              ; the entry, at the limit
    CALL LoadBcde                       ; BCDE = the limit
    PUSH HL
    CALL CompareSingle                  ; A = the sign of the variable less the limit
    JR EndOrRepeatLoop
.endproc

;; Steps an integer loop variable, giving Overflow if it leaves the integer range, and compares it with the limit.
.proc StepIntegerLoop
    LD BC,12                            ; skip the padding
    ADD HL,BC
    LD C,[HL]                           ; BC = the integer STEP
    INC HL
    LD B,[HL]
    INC HL
    EX [SP],HL                          ; keep the entry pointer, HL = the variable
    LD E,[HL]                           ; DE = its value
    INC HL
    LD D,[HL]
    PUSH HL
    LD L,C
    LD H,B

    ;; Adds the integer STEP in HL to the variable in DE.
    ;; Also: INXTDO (GWBAS)
    AddStep:
    CALL AddIntegers
    LD A,[ValueType]                    ; no longer an integer after an overflow
    CP 2
    JP NZ,OverflowError

    ;; Stores the integer loop variable's new value and compares it with the limit.
    ;;
    ;; In: HL = the new value
    ;; Also: IFORIN (GWBAS)
    StoreValue:
    EX DE,HL
    POP HL
    LD [HL],D                           ; store the new value
    DEC HL
    LD [HL],E
    POP HL                              ; the entry, at the limit
    PUSH DE
    LD E,[HL]                           ; DE = the limit
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL                          ; keep the entry pointer, HL = the value
    CALL CompareIntegers                ; A = the sign of the value less the limit
.endproc

;; Ends the loop if the variable passed its limit, else continues after the FOR statement.
;;
;; The stack holds the entry pointer, then the STEP's sign.
;;
;; In: A = the sign of the variable less the limit
;; Also: FINNXT (GWBAS)
.proc EndOrRepeatLoop
    POP HL
    POP BC
    SUB B                               ; zero when the variable is past the limit
    CALL LoadBcde                       ; DE = the FOR's line, BC = its text
    JR Z,FinishLoop
    EX DE,HL
    LD [CurrentLine],HL                 ; back to the FOR's line
    LD L,C
    LD H,B
    JP PushForToken                     ; run the loop's body again
.endproc

;; Steps a double precision loop variable and compares it with the limit.
.proc StepFloatLoop
    CALL AddDoubleAtHl                  ; Accumulator = the variable plus the STEP
    POP HL
    CALL StoreNumberAtHl                ; store it in the variable
    POP HL                              ; the entry, at the limit
    CALL LoadArgumentByType             ; Argument = the limit
    PUSH DE                             ; the entry past the limit
    CALL CompareWithArgument        ; A = the sign of the variable less the limit
    JR EndOrRepeatLoop
.endproc

;; Drops the finished FOR entry and runs the next statement, or steps the next variable after a comma.
;; Also: LOOPDN (GWBAS)
.proc FinishLoop
    LD SP,HL                            ; drop the FOR entry
    LD [SavedStack],HL
    EX DE,HL
    LD HL,[Scratch]                     ; the text after the variable
    LD A,[HL]
    CP ','                              ; another variable?
    JP NZ,NextStatement
    RST $10                             ; GetNextCharacter
    CALL StepLoop                       ; the return address isn't used: the stack is reset
.endproc
