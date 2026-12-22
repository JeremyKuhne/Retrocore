; retrocore: style=strict
;; MBASIC 5.21: NEW, CLEAR, NEXT AND THE OTHER SMALL STATEMENTS (BIMISC)
;;
;; The statements that reset or stop the interpreter, and the helpers the whole program shares with them. It
;; corresponds to GW-BASIC's BIMISC.ASM, from SCRATH to <IsLetter> and CLEAR, followed by NEXT from NEXT86.ASM, in
;; the same order:
;;
;; - <InitializeFiles> marks every file closed and falls into NEW, for the first start (Init.asm).
;; - NEW (<NewStatement>, <EraseProgram>) empties the program and falls into <ResetProgramState>, which RUN also uses,
;;   and <ClearVariables>, which clears the variables, the arrays, the strings, the DATA pointer and the default
;;   types. <ClearVariables> falls into <ResetStack>, which resets the stack and the string temporaries; <SetStack> is
;;   its second half, which error recovery enters with its own stack pointer.
;; - <CompareHlDe> and <CheckCharacter> are the 8080 source's COMPAR and SYNCHK restarts, called here as subroutines:
;;   <CompareHlDe> compares HL with DE, and <CheckCharacter> checks the text for the character in the byte after its
;;   call.
;; - RESTORE, STOP and END, then <StopProgram>, <StopWithBreak> and <FinishStop>, which stop the program and remember
;;   where for CONT. <EchoControlO> and <EchoControlCharacter> echo ^O and ^C, then CONT, NULL, TRON and TROFF.
;; - SWAP and ERASE, then <PopAfHl>, <IsTextLetter> and <IsLetter> (letter tests), CLEAR, <SubtractDeFromHl> and NEXT.
;; - <IsOutputToFile> tests whether a file is in use.
;;
;; Runs at $430A-$465B. The main entry points are the statement handlers, which <ExecuteStatement> reaches through
;; <StatementTable>, and <ResetProgramState>, <ClearVariables>, <ResetStack>, <CompareHlDe>, <CheckCharacter>,
;; <StopWithBreak>, <EchoControlCharacter>, <IsTextLetter>, <IsLetter>, <NextLoopStatement::FromFor> and
;; <IsOutputToFile>, which the rest of the program calls.

;; Marks every file closed and closes them, then falls into NEW, for the first start (Init.asm).
;;
;; The first byte of each file's data block, in the table at <FileBlocks>, is set to 0 (closed), for MAXFILES
;; (<HighestFile>) plus one files, file 0 being LOAD's and SAVE's.
;; Also: NODSKS (GWBAS)
.proc InitializeFiles
    LD A,[HighestFile]              ; the number of files
    LD B,A
    LD HL,FileBlocks                ; the table of their data blocks
    XOR A
    INC B                           ; and file 0
    NextFile:
    LD E,[HL]                       ; DE = the next data block
    INC HL
    LD D,[HL]
    INC HL
    LD [DE],A                       ; its mode: closed
    DEC B
    JP NZ,NextFile
    CALL CloseAllFiles              ; close all files
    XOR A                           ; zero set, so NEW's RET NZ falls through
.endproc

;; Runs NEW: erases the program and clears all variables.
;;
;; <InitializeFiles>, just before it, falls in here with zero set.
;;
;; In:    zero = set at the end of the statement
;; Also: ST_NEW (L2BAS), SCRATH (GWBAS)
.proc NewStatement
    RET NZ                          ; NEW takes no argument: leave it to the syntax check
.endproc

;; Erases the program and clears all variables, for <NewStatement> and the statements that load a program.
;;
;; Out:   HL = <ProgramStart>-1, A = 0
;; Also: SCRTCH (GWBAS)
.proc EraseProgram
    LD HL,[ProgramStart]
    CALL TroffStatement             ; trace off, and A = 0
    LD [ProtectedProgram],A         ; no longer a protected program
    LD [AutoNumbering],A            ; AUTO off
    LD [LinePointers],A             ; no line numbers have been turned into pointers
    LD [HL],A                       ; a zero link: the program is empty
    INC HL
    LD [HL],A
    INC HL
    LD [VariablesStart],HL          ; the variables start right after it
.endproc

;; Clears the variables, strings and DATA pointer, and resets the stack, to run from the program's start.
;;
;; Out:   HL = <ProgramStart>-1, the text pointer before the first line, A = 0
;; Also: RUNC (GWBAS)
.proc ResetProgramState
    LD HL,[ProgramStart]
    DEC HL                          ; just before the first line, as NextStatement expects
.endproc

;; Clears the variables, arrays and strings, the ON ERROR state and the DATA pointer, and resets the stack.
;;
;; Unless a CHAIN MERGE is under way (<Merging>), it also forgets OPTION BASE, makes every letter single
;; precision and closes the files. A CHAIN (<Chaining>) keeps the strings, which it has moved out of the way.
;; It falls into <ResetStack>, which replaces the caller's stack.
;;
;; In:    HL = the text pointer to hand back
;; Out:   HL = the same text pointer, A = 0
;; Also: CLEARC (GWBAS)
.proc ClearVariables
    LD [Work],HL                    ; LoadWorkAndReturn returns it
    LD A,[Merging]                  ; a CHAIN MERGE keeps the default types
    OR A
    JP NZ,KeepTypes
    XOR A
    LD [OptionBaseSet],A            ; no OPTION BASE seen
    LD [OptionBase],A               ; OPTION BASE 0
    LD B,$1A                        ; one type for each letter, A to Z
    LD HL,DefaultTypes
    ;; Sets each of the 26 letters' default types to single precision, the loop of <ClearVariables>.
    ;; Also: LOPDFT (GWBAS)
    NextLetter:
    LD [HL],$04                     ; 4 = single precision
    INC HL
    DEC B
    JP NZ,NextLetter
    ;; Restarts the random numbers and clears the rest of the variables, the part of <ClearVariables> a CHAIN MERGE does
    ;; too.
    ;; Also: LEVDTB (GWBAS)
    KeepTypes:
    LD DE,FirstRandomNumber         ; the first seed
    LD HL,LastRandomNumber
    CALL CopyFourBytes              ; LastRandomNumber = the seed again
    LD HL,RandomNudgeCount
    XOR A
    LD [HL],A                       ; and the generator's three counters back to zero
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    XOR A
    LD [InErrorHandler],A           ; not inside an error trap
    LD L,A
    LD H,A
    LD [ErrorTrap],HL               ; no ON ERROR GOTO line
    LD [StoppedText],HL             ; nothing to CONTinue
    LD HL,[MemoryTop]
    LD A,[Chaining]                 ; a CHAIN keeps its strings
    OR A
    JP NZ,EmptyTables
    LD [StringsBottom],HL           ; the string space is empty
    ;; Resets the DATA pointer and empties the simple variables and arrays, the end of <ClearVariables>.
    ;; Also: GODFRE (GWBAS)
    EmptyTables:
    XOR A                           ; zero: RESTORE to the start of the program
    CALL RestoreStatement
    LD HL,[VariablesStart]
    LD [ArraysStart],HL             ; no simple variables
    LD [ArraysEnd],HL               ; no arrays
    LD A,[Merging]                  ; a CHAIN MERGE leaves the files open
    OR A
    CALL Z,CloseAllFiles
.endproc

;; Resets the stack, discarding FOR, GOSUB and WHILE entries, and the string temporaries.
;;
;; It also turns off output to the printer or a file, frees the user functions' parameters and allows subscripts
;; again. The new stack starts with a zero word, so <FindForFrame> always stops at a non-FOR entry at its bottom.
;;
;; In:    Work = the value to return in HL
;; Out:   HL = <Work>, A = 0
;; Also: STKINI (GWBAS)
.proc ResetStack
    POP BC                          ; BC = the caller's return address
    LD HL,[StackTop]
    DEC HL                          ; room for the zero word
    DEC HL
    LD [StatementStack],HL          ; the stack an error recovers to
    INC HL
    INC HL
.endproc

;; Sets the stack pointer to HL and finishes <ResetStack>'s reset.
;;
;; In:    HL = the new stack top, BC = the address to return to, Work = the value to return in HL
;; Out:   HL = <Work>, A = 0
;; Also: STKERR (GWBAS)
.proc SetStack
    LD SP,HL
    LD HL,TemporaryDescriptors
    LD [NextTemporary],HL           ; no string temporaries
    CALL ClearOverflowState         ; overflows print their message again
    CALL FinishPrinter              ; end any line on the printer
    CALL FinishPrint                ; output back to the console
    XOR A
    LD H,A
    LD L,A
    LD [ParameterLength],HL         ; no active parameters
    LD [NoFunctions],A              ; no user function active
    LD [NewParameterLength],HL      ; no parameters being built
    LD [ActiveFunctions],HL         ; no functions active
    LD [PreviousParameters],HL      ; no parameter blocks on the stack
    LD [SubscriptMode],A            ; allow subscripts
    PUSH HL                         ; the zero word at the bottom of the stack
    PUSH BC                         ; and the return address on the new stack
.endproc

;; Loads HL from <Work> and returns.
;;
;; Out:   HL = <Work>
;; Keeps: AF, BC, DE
;; Also: GTMPRT (GWBAS)
.proc LoadWorkAndReturn
    LD HL,[Work]
    RET
.endproc

;; Compares HL with DE.
;;
;; Out:   zero = set if HL = DE, carry = set if HL < DE
;; Uses:  A
;; Keeps: BC, DE, HL
;; Also: DCOMPR (GWBAS)
.proc CompareHlDe
    LD A,H
    SUB D                           ; the high bytes decide, unless they are equal
    RET NZ
    LD A,L
    SUB E
    RET
.endproc

;; Checks that the text at HL is the character in the byte after the call, then fetches the next character.
;;
;; Called as CALL <CheckCharacter> followed by the expected character, the 8080 source's SYNCHK. It returns past that
;; byte, and gives a Syntax error if the text does not match.
;;
;; In:    HL = the text, the byte after the call = the character expected
;; Out:   HL = the next character's address, A = the next character, as <GetNextCharacter> returns it
;; Errors: Syntax error if the character is not there
;; Also: SYNCHR (GWBAS)
.proc CheckCharacter
    LD A,[HL]
    EX [SP],HL                      ; HL = the return address, at the expected character
    CP [HL]
    JP NZ,Mismatch
    INC HL                          ; return past it
    EX [SP],HL
    INC HL                          ; skip the matched character
    LD A,[HL]
    CP $3A
    RET NC                          ; not a digit or a space: no more to do
    JP ReadBelowColon               ; the rest of GetNextCharacter
    ;; Gives a Syntax error for <CheckCharacter>.
    ;; Also: SYNERR (GWBAS)
    Mismatch:
    JP SyntaxError
.endproc

;; Runs RESTORE: points the DATA pointer at the start of the program, or at the given line.
;;
;; In:    HL = the text after RESTORE, zero = set if no line number follows
;; Out:   HL = the text after the statement
;; Errors: Undefined line number if the line does not exist
;; Also: ST_RESTORE (L2BAS), RESTORE (GWBAS)
.proc RestoreStatement
    EX DE,HL                        ; keep the text pointer
    LD HL,[ProgramStart]
    JP Z,StartDataAtLine            ; no line number: the start of the program
    EX DE,HL
    CALL ReadLineNumber             ; DE = the line number
    PUSH HL
    CALL FindLine                   ; BC = the line, carry = set if found
    LD H,B
    LD L,C
    POP DE                          ; DE = the text pointer
    JP NC,UndefinedLine             ; no such line
.endproc

;; Sets <DataPointer> to HL-1, just before a line, and returns with the text pointer in HL.
;;
;; In:    HL = the line `READ` starts at, DE = the text pointer
;; Out:   HL = the text pointer, DE = the new <DataPointer>
;; Entry: SetPointer = sets <DataPointer> to HL itself, for `READ`'s end
;; Also: BGNRST (GWBAS)
.proc StartDataAtLine
    DEC HL
    ;; Also: RESFIN (GWBAS)
    SetPointer:
    LD [DataPointer],HL             ; READ finishes come here too
    EX DE,HL
    RET
.endproc

;; Runs STOP: stops the program with the Break message, ready for CONT.
;;
;; In:    zero = set at the end of the statement
;; Also: ST_STOP (L2BAS), STOP (GWBAS)
.proc StopStatement
    RET NZ                          ; STOP takes no argument
    INC A                           ; nonzero: print the Break message
    JP StopProgram
.endproc

;; Runs END: closes the files and stops the program without a message.
;;
;; In:    zero = set at the end of the statement
;; Also: ST_END (L2BAS), ENDST (GWBAS)
.proc EndStatement
    RET NZ                          ; END takes no argument
    PUSH AF
    CALL Z,CloseAllFiles
    POP AF                          ; zero again: no message
.endproc

;; Saves the text pointer for CONT, frees the string temporaries and stops the program.
;;
;; In:    HL = the text pointer, zero = clear to print the Break message
;; Also: CONSTP (GWBAS)
.proc StopProgram
    LD [StatementText],HL           ; where CONT resumes
    LD HL,TemporaryDescriptors
    LD [NextTemporary],HL           ; discard the string temporaries
    .byte $21                       ; LD HL,nn: skips the OR $FF
.endproc

;; Stops the program with the Break message, discarding the return address to <NextStatement>: Control-C's entry from
;; INPUT, LINE INPUT and RANDOMIZE's prompt for a seed.
;; Also: STPEND (GWBAS)
.proc StopWithBreak
    OR $FF                          ; nonzero: print the Break message
    POP BC                          ; discard the return address to NextStatement
.endproc

;; Stops the program, remembering the line and statement for CONT unless in direct mode, and goes to Ready.
;;
;; In:    CurrentLine = the line, StatementText = the statement, zero = clear to print Break in the line
;; Also: ENDCON (GWBAS)
.proc FinishStop
    LD HL,[CurrentLine]
    PUSH HL                         ; the line for Break in
    PUSH AF                         ; and whether to print it
    LD A,L
    AND H
    INC A                           ; line 65535 is direct mode
    JP Z,ShowMessage                ; which cannot be continued
    LD [StoppedLine],HL             ; the line for CONT to resume in
    LD HL,[StatementText]
    LD [StoppedText],HL             ; and the statement
    ;; Finishes a stop: prints Break in the line if the saved flag is nonzero, else goes straight to Ready.
    ;; Also: DIRIS (GWBAS)
    ShowMessage:
    XOR A
    LD [OutputSuppressed],A         ; cancel ^O, so the message is seen
    CALL FinishPrinter              ; end any line on the printer
    CALL StartNewLine               ; start a new line if the cursor is not at its start
    POP AF
    LD HL,BreakMessage
    JP NZ,ReportMessage             ; "Break in" the line, then Ready
    JP ShowReady                    ; END: Ready without a message
.endproc

;; Echoes ^O, for the Control-O that turns console output off and on.
;; Also: CTROPT (GWBAS)
.proc EchoControlO
    LD A,$0F                        ; Control-O
.endproc

;; Echoes a control character as ^ and its letter, then a new line.
;;
;; A Control-C also turns off output to the printer and cancels ^O.
;;
;; In:    A = the control character
;; Also: CTRLPT (GWBAS)
.proc EchoControlCharacter
    PUSH AF
    SUB $03                         ; Control-C?
    JP NZ,PrintLetter
    LD [PrinterOutput],A            ; output back to the console
    LD [OutputSuppressed],A         ; cancel ^O
    ;; Prints the ^ and the control character's letter, and a new line.
    ;; Also: NTCTCT (GWBAS)
    PrintLetter:
    LD A,$5E                        ; ^
    CALL PrintCharacter
    POP AF
    ADD A,$40                       ; the control character's letter
    CALL PrintCharacter
    JP PrintNewLine
.endproc

;; Runs CONT: resumes the program at the statement where it stopped, or gives a Can't continue error.
;;
;; Out:   HL = the statement to resume at, CurrentLine = its line
;; Errors: Can't continue if nothing stopped, or the program was changed
;; Also: ST_CONT (L2BAS), CONT (GWBAS)
.proc ContStatement
    LD HL,[StoppedText]             ; zero: nothing to continue
    LD A,H
    OR L
    LD DE,ERROR_CANT_CONTINUE       ; Can't continue
    JP Z,ReportError
    EX DE,HL                        ; keep the resume position
    LD HL,[StoppedLine]
    EX DE,HL
    EX DE,HL
    LD [CurrentLine],HL             ; back in the line that stopped
    EX DE,HL                        ; HL = where to resume, then on to NextStatement
    RET
.endproc

;; Runs NULL: sets the number of nulls printed after each new line.
;;
;; In:    HL = the text after NULL
;; Also: NULL (GWBAS)
.proc NullStatement
    CALL EvaluateByte               ; A = the count
    RET NZ                          ; it must end the statement
    INC A                           ; PrintNewLine expects at least 1
    LD [NullCount],A
    RET
.endproc

;; Runs TRON: turns on the trace of line numbers.
;; Also: ST_TRON (L2BAS), TON (GWBAS)
.proc TronStatement
    .byte $3E                       ; LD A,n: a nonzero A, skipping the XOR A
.endproc

;; Runs TROFF: turns off the trace of line numbers.
;;
;; Out:   A = 0 (from TROFF)
;; Also: ST_TROFF (L2BAS), TOFF (GWBAS)
.proc TroffStatement
    XOR A                           ; zero: no trace
    LD [TraceMode],A
    RET
.endproc

;; Runs SWAP: exchanges the values of two variables of the same type.
;;
;; In:    HL = the text after SWAP
;; Out:   HL = the text after the second variable
;; Errors: Type mismatch if the types differ; Illegal function call if the second is a new simple
;;   variable, since making it moves the arrays
;; Also: SWAP (GWBAS)
.proc SwapStatement
    CALL FindVariable               ; DE = the first variable's value
    PUSH DE
    PUSH HL
    LD HL,SwapValue
    CALL CopyNumber                 ; SwapValue = the first value
    LD HL,[ArraysStart]             ; to notice the variables moving
    EX [SP],HL
    CALL TestValueType
    PUSH AF                         ; the first value's type
    CALL CheckCharacter
    .byte ','
    CALL FindVariable               ; DE = the second variable's value
    POP AF
    LD B,A
    CALL TestValueType              ; the second value's type
    CP B
    JP NZ,TypeMismatchError
    EX [SP],HL                      ; HL = the old ArraysStart, keep the text pointer
    EX DE,HL
    PUSH HL                         ; the second value
    LD HL,[ArraysStart]
    CALL CompareHlDe
    JP NZ,ToIllegalFunctionCall     ; making the second variable moved the arrays
    POP DE
    POP HL
    EX [SP],HL                      ; HL = the first value, keep the text pointer
    PUSH DE
    CALL CopyNumber                 ; the second value into the first
    POP HL
    LD DE,SwapValue
    CALL CopyNumber                 ; the first value into the second
    POP HL
    RET
.endproc

;; Gives an Illegal function call error.
;; Also: GFCERR (GWBAS)
.proc ToIllegalFunctionCall
    JP IllegalFunctionCall
.endproc

;; Runs ERASE: deletes the named arrays, moving the arrays above each one down.
;;
;; In:    HL = the text after ERASE
;; Out:   HL = the text after the last array
;; Errors: Illegal function call if an array is not dimensioned
;; Also: ERASE (GWBAS)
.proc EraseStatement
    LD A,$01
    LD [SubscriptMode],A            ; FindVariable: ERASE wants an array's entry
    CALL FindVariable               ; BC = the address of its dimension count, DE = its size
    JP NZ,ToIllegalFunctionCall     ; no such array
    PUSH HL
    LD [SubscriptMode],A            ; A = 0 again
    LD H,B
    LD L,C                          ; HL = the address of the dimension count
    DEC BC                          ; back over the size, to the name's last byte
    DEC BC
    DEC BC
    ;; Backs BC up over the array name's extra characters, which have bit 7 set, to the start of its entry.
    ;; Also: LPBKNM (GWBAS)
    BackOverName:
    LD A,[BC]
    DEC BC
    OR A
    JP M,BackOverName
    DEC BC
    DEC BC
    ADD HL,DE                       ; HL = the end of the array
    EX DE,HL
    LD HL,[ArraysEnd]
    ;; Moves the arrays from DE to <ArraysEnd> down to BC, over the erased array.
    ;; Also: ERSLOP (GWBAS)
    MoveDown:
    CALL CompareHlDe
    LD A,[DE]
    LD [BC],A
    INC DE
    INC BC
    JP NZ,MoveDown
    DEC BC
    LD H,B
    LD L,C
    LD [ArraysEnd],HL               ; the arrays end lower now
    POP HL
    LD A,[HL]
    CP $2C                          ; another array after a comma?
    RET NZ
    CALL GetNextCharacter
    JP EraseStatement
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
;; In:    HL = the character
;; Out:   A = the character, carry = clear for a letter
;; Keeps: BC, DE, HL
;; Also: ISLET (GWBAS)
.proc IsTextLetter
    LD A,[HL]
.endproc

;; Tests whether A is a letter.
;;
;; In:    A = the character
;; Out:   carry = clear for a letter
;; Keeps: A, BC, DE, HL
;; Also: ISLET2 (GWBAS)
.proc IsLetter
    CP $41                          ; below A
    RET C
    CP $5B                          ; above Z: carry clear, then set
    CCF
    RET
.endproc

;; Goes on to <ClearVariables>, for CLEAR.
;; Also: GCLERC (GWBAS)
.proc ToClearVariables
    JP ClearVariables
.endproc

;; Runs CLEAR: clears the variables, and can set the top of memory and the stack's size.
;;
;; The syntax is CLEAR [,[top][,stack]]. A first argument, the string space of older BASICs, is read and
;; ignored. The stack's size defaults to its present size.
;;
;; In:    HL = the text after CLEAR, zero = set if nothing follows
;; Errors: Illegal function call for a size of 0; Out of memory if there is no room
;; Also: ST_CLEAR (L2BAS), CLEAR (GWBAS)
.proc ClearStatement
    JP Z,ToClearVariables           ; no arguments: just clear
    CP $2C
    JP Z,ReadTop                    ; no first argument
    CALL EvaluateIndex              ; the ignored first argument
    DEC HL
    CALL GetNextCharacter
    JP Z,ToClearVariables
    ;; Reads CLEAR's top of memory, after the comma.
    ;; Also: CSKPCM (GWBAS)
    ReadTop:
    CALL CheckCharacter
    .byte ','
    JP Z,ToClearVariables
    EX DE,HL
    LD HL,[StackTop]                ; DE = the present top: the default
    EX DE,HL
    CP $2C
    JP Z,ReadStackSize              ; no top given
    CALL ReadMemorySize             ; DE = the new top of memory
    ;; Reads CLEAR's stack size, if there is one.
    ;; Also: CLEARS (GWBAS)
    ReadStackSize:
    DEC HL
    CALL GetNextCharacter
    PUSH DE                         ; the new top
    JP Z,UsePresentStackSize        ; no stack size: keep the present one
    CALL CheckCharacter
    .byte ','
    JP Z,UsePresentStackSize
    CALL ReadMemorySize             ; DE = the stack size
    DEC HL
    CALL GetNextCharacter
    JP NZ,SyntaxError               ; nothing may follow
.endproc

;; Checks the new top of memory and stack size, sets them and clears.
;;
;; The text pointer takes the new top of memory's place on the stack.
;;
;; In:    DE = the stack size, HL = the text pointer, SP = at the new top of memory
;; Also: CLEART (GWBAS)
.proc SetMemoryLimits
    EX [SP],HL                      ; keep the text pointer, HL = the new top
    PUSH HL
    LD HL,$004E                     ; the stack must be over 78 bytes
    CALL CompareHlDe
    JP NC,ToOutOfMemory
    POP HL
    CALL SubtractDeFromHl           ; DE = the top less the stack: the stack's bottom
    JP C,ToOutOfMemory              ; more stack than memory
    PUSH HL
    LD HL,[VariablesStart]
    LD BC,$0014                     ; 20 bytes to spare above the program
    ADD HL,BC
    CALL CompareHlDe
    JP NC,ToOutOfMemory             ; no room: do not even clear
    EX DE,HL
    LD [MemoryTop],HL               ; the strings start below the stack
    POP HL
    LD [StackTop],HL                ; the new top
    POP HL                          ; the text pointer
    JP ToClearVariables
.endproc

;; Evaluates a memory size for CLEAR, which may not be zero.
;;
;; In:    HL = the text
;; Out:   DE = the size, HL = the text after it
;; Errors: Illegal function call for zero
;; Also: GETMPM (GWBAS)
.proc ReadMemorySize
    CALL EvaluateAddress            ; DE = the expression's integer
    LD A,D
    OR E
    JP Z,IllegalFunctionCall
    RET
.endproc

;; Gives an Out of memory error.
;; Also: GOMERR (GWBAS)
.proc ToOutOfMemory
    JP OutOfMemoryError
.endproc

;; Uses the present stack size, <StackTop>-<MemoryTop>, as CLEAR's stack size.
;; Also: CDFSTK (GWBAS)
.proc UsePresentStackSize
    PUSH HL
    LD HL,[StackTop]
    EX DE,HL
    LD HL,[MemoryTop]
    LD A,E                          ; DE = StackTop-MemoryTop
    SUB L
    LD E,A
    LD A,D
    SBC A,H
    LD D,A
    POP HL
    JP SetMemoryLimits
.endproc

;; Subtracts DE from HL into DE.
;;
;; In:    HL, DE = the numbers
;; Out:   DE = HL-DE, carry = set if DE was greater
;; Uses:  A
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

;; Runs NEXT: steps the loop variable and loops back to the FOR unless it passed its limit.
;;
;; Each variable of a comma list is stepped in turn. A FOR statement uses the same code, through
;; <NextLoopStatement::FromFor>, to check whether its loop runs at all: <CheckingLoop> is then zero, and the variable
;; is given its first value, <ForStart>, instead of being stepped.
;;
;; In:    HL = the text after NEXT, zero = set if no variable follows
;; Errors: NEXT without FOR, and Overflow if an integer variable leaves the integer range
;; Entry: FromFor = FOR's entry, which sets <CheckingLoop> to zero, with the AF <NextLoopStatement> pushes on the stack
;; Also: ST_NEXT (L2BAS), NEXT (GWBAS)
.proc NextLoopStatement
    PUSH AF
    .byte $F6                       ; OR n: a nonzero A, skipping the XOR A
    ;; Also: NEXTS (GWBAS)
    FromFor:
    XOR A                           ; zero: called from FOR
    LD [CheckingLoop],A
    POP AF
    LD DE,$0000                     ; no variable: any FOR matches
.endproc

;; Steps the loop variable named at HL, or the innermost loop's if none is named.
;;
;; In:    HL = the text, zero = set if no variable follows, DE = 0 for any loop then
;; Also: NEXTC (GWBAS)
.proc StepLoop
    LD [NextText],HL                ; this NEXT's text
    CALL NZ,FindVariable            ; DE = the named variable
    LD [Work],HL                    ; the text after it, for FinishLoop
    CALL FindForFrame               ; HL = the variable's FOR entry
    JP NZ,NextWithoutForError
    LD SP,HL                        ; discard the inner FOR and GOSUB entries
    PUSH DE
    LD E,[HL]                       ; DE = the entry's NEXT text pointer
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD HL,[NextText]
    CALL CompareHlDe
    JP NZ,NextWithoutForError       ; this FOR belongs to another NEXT
    POP HL
    POP DE
    PUSH DE                         ; the variable
    LD A,[HL]                       ; the sign of the STEP
    PUSH AF
    INC HL
    PUSH DE
    LD A,[HL]                       ; negative for an integer loop
    INC HL
    OR A
    JP M,StepIntegerLoop
    CALL LoadSingle                 ; FAC = the STEP
    EX [SP],HL                      ; keep the entry pointer, HL = the variable
    PUSH HL
    LD A,[CheckingLoop]             ; FOR's check?
    OR A
    JP NZ,StoreAndCompare
    LD HL,ForStart
    CALL LoadSingle                 ; FAC = the first value
    XOR A                           ; zero: do not add
    ;; Adds the variable to the STEP in the FAC, unless this is FOR's check, and compares it with the limit.
    ;; Also: NXTDO (GWBAS)
    StoreAndCompare:
    CALL NZ,AddSingleAtHl           ; FAC = the variable plus the STEP
    POP HL
    CALL StoreSingle                ; store it in the variable
    POP HL                          ; the entry, at the limit
    CALL LoadBcde                   ; BCDE = the limit
    PUSH HL
    CALL CompareSingle              ; A = the sign of the variable less the limit
    JP EndOrRepeatLoop
.endproc

;; Steps an integer loop variable, giving an Overflow error if it leaves the integer range.
;; Also: INTNXT (GWBAS)
.proc StepIntegerLoop
    INC HL                          ; skip the four filler bytes
    INC HL
    INC HL
    INC HL
    LD C,[HL]                       ; BC = the integer STEP
    INC HL
    LD B,[HL]
    INC HL
    EX [SP],HL                      ; keep the entry pointer, HL = the variable
    LD E,[HL]                       ; DE = its value
    INC HL
    LD D,[HL]
    PUSH HL
    LD L,C
    LD H,B
    LD A,[CheckingLoop]             ; FOR's check?
    OR A
    JP NZ,AddStep
    LD HL,[ForStart]                ; the first value
    JP StoreValue
    ;; Adds the integer STEP in HL to the variable in DE.
    ;; Also: INXTDO (GWBAS)
    AddStep:
    CALL AddIntegers
    LD A,[ValueType]                ; single precision after an overflow
    CP $04
    JP Z,OverflowError
    ;; Stores the integer loop variable's new value and compares it with the limit.
    ;;
    ;; In:    HL = the new value
    ;; Also: IFORIN (GWBAS)
    StoreValue:
    EX DE,HL
    POP HL
    LD [HL],D                       ; store the new value
    DEC HL
    LD [HL],E
    POP HL                          ; the entry, at the limit
    PUSH DE
    LD E,[HL]                       ; DE = the limit
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL                      ; keep the entry pointer, HL = the value
    CALL CompareIntegers            ; A = the sign of the value less the limit
.endproc

;; Ends the loop if the variable passed its limit, else continues after the FOR statement.
;;
;; The stack holds the entry pointer, then the STEP's sign.
;;
;; In:    A = the sign of the variable less the limit
;; Also: FINNXT (GWBAS)
.proc EndOrRepeatLoop
    POP HL
    POP BC
    SUB B                           ; zero when the variable is past the limit
    CALL LoadBcde                   ; DE = the FOR's line, BC = its text
    JP Z,FinishLoop
    EX DE,HL
    LD [CurrentLine],HL             ; back to the FOR's line
    LD L,C
    LD H,B
    JP ContinueFor                  ; run the loop's body again
.endproc

;; Drops the finished FOR entry and runs the next statement, or steps the next variable after a comma.
;; Also: LOOPDN (GWBAS)
.proc FinishLoop
    LD SP,HL                        ; drop the FOR entry
    LD [StatementStack],HL
    LD HL,[Work]                    ; the text after the variable
    LD A,[HL]
    CP $2C                          ; another variable?
    JP NZ,NextStatement
    CALL GetNextCharacter
    CALL StepLoop                   ; never returns: the call is for FindForFrame's sake
.endproc

;; Tests whether a file is in use for output, or for input in <ReadLineCharacter>.
;;
;; Out:   zero = clear if it is, <ActiveFile> being nonzero
;; Uses:  A
;; Keeps: BC, DE, HL
;; Also: ISFLIO (GWBAS)
.proc IsOutputToFile
    PUSH HL
    LD HL,[ActiveFile]
    LD A,H
    OR L
    POP HL
    RET
.endproc
