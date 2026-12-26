; retrocore: style=strict

;; The statements that decide where the program goes on, READ, and the memory's: CLEAR, POKE and OUT.

;; The statement STOP.
;; Errors: STOP statement
;; Also: STOP (SPECROM)
.proc StopStatement
    RST $08
    .byte ErrorCode::STOP_STATEMENT
.endproc

;; The statement IF: goes on after THEN if the number isn't 0, and otherwise with the next line.
;; Also: IF (SPECROM)
.proc IfStatement
    POP BC                              ; the return to StatementDone
    CALL IsRunning
    JR Z,GoOn
    RST $28                             ; off the stack; DE is still its address
    .byte CalcOp::DELETE
    .byte CalcOp::END
    EX DE,HL
    CALL IsZero
    JP C,EndOfLine                      ; 0: false
    ;; Also: IF_1 (SPECROM)
    GoOn:
    JP NextStatement::RunOne
.endproc

;; The statement FOR: starts a loop.
;;
;; The variable grows to 18 bytes after its name: the value, the limit, the step, and the line and the statement after
;; this one. If the loop isn't to run at all, it looks for its NEXT, and goes on after that.
;; In: CalculatorStack = the first value and the limit; A = the next character
;; Errors: FOR without NEXT, Out of memory, Nonsense in BASIC
;; Also: FOR (SPECROM)
.proc ForStatement
    CP Token::STEP
    JR NZ,StepOfOne
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    JR Reorder
    ;; Also: F_USE_1 (SPECROM)
    StepOfOne:
    CALL EndOfStatement
    RST $28
    .byte CalcOp::ONE
    .byte CalcOp::END
    ;; Also: F_REORDER (SPECROM)
    Reorder:
    RST $28                             ; first, limit, step
    .byte CalcOp::STORE+0               ; calculator's memory 0 = the step
    .byte CalcOp::DELETE                ; first, limit
    .byte CalcOp::EXCHANGE              ; limit, first
    .byte CalcOp::RECALL+0              ; limit, first, step
    .byte CalcOp::EXCHANGE              ; limit, step, first
    .byte CalcOp::END
    CALL Assign                         ; assigns the first value: HL = the variable's value
    LD [CalculatorMemory],HL            ; cells 0 to 2 are the value, the limit and the step
    DEC HL
    LD A,[HL]
    SET 7,[HL]                          ; the name of a loop's variable
    LD BC,NUMBER_SIZE+1
    ADD HL,BC
    RLCA
    JR C,StoreLimits                    ; it was a loop's already
    LD C,LOOP_SIZE-NUMBER_SIZE
    CALL MakeRoom
    INC HL
    ;; Also: F_L_S (SPECROM)
    StoreLimits:
    PUSH HL                             ; after the value
    RST $28
    .byte CalcOp::DELETE                ; HL = the limit's address in the stack, DE = the step's
    .byte CalcOp::DELETE
    .byte CalcOp::END
    POP HL
    EX DE,HL
    LD C,2*NUMBER_SIZE
    LDIR
    LD HL,[LineNumber]
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD D,[IY+StatementNumber-ErrorNumber]
    INC D                               ; the statement after this one
    INC HL
    LD [HL],D
    CALL TestLoop
    RET NC                              ; the loop runs

    ; It doesn't run: looks for NEXT with the same letter.
    LD B,[IY+StringLength-ErrorNumber]  ; the name's letter
    LD HL,[LineNumber]
    LD [NewLineNumber],HL
    LD A,[StatementNumber]
    NEG
    LD D,A                              ; D = the statements to count down from
    LD HL,[TextPointer]
    LD E,Token::NEXT
    ;; Also: F_LOOP (SPECROM)
    FindNext:
    PUSH BC
    LD BC,[NextLine]                    ; the line after, for the search
    CALL FindKeyword
    LD [NextLine],BC
    POP BC
    JR C,NoNext
    RST $20
    OR 'a'-'A'
    CP B
    JR Z,NextFound
    RST $20
    JR FindNext
    ;; Also: F_FOUND (SPECROM)
    NextFound:
    RST $20
    LD A,1
    SUB D
    LD [NewStatement],A
    RET
    ;; Also: REPORT_I (SPECROM)
    NoNext:
    RST $08
    .byte ErrorCode::FOR_WITHOUT_NEXT
.endproc

;; Finds the next statement with a keyword, in this line or those after it.
;; In: HL = the end of the statement before; E = the keyword; BC = the line after; D = 0, or the statements to count
;; from
;; Out: carry = set if there is none; TextPointer = before the statement; NewLineNumber = its line's number, if it is
;; in another line; BC = the line after that; D = 0 less the statements passed
;; Also: LOOK_PROG (SPECROM)
.proc FindKeyword
    LD A,[HL]
    CP ':'
    JR Z,Search
    ;; Also: LOOK_P_1 (SPECROM)
    NextLine:
    INC HL
    LD A,[HL]
    AND $C0
    SCF
    RET NZ                              ; the program's end
    LD B,[HL]
    INC HL
    LD C,[HL]
    LD [NewLineNumber],BC
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH HL
    ADD HL,BC
    LD B,H
    LD C,L
    POP HL
    LD D,0
    ;; Also: LOOK_P_2 (SPECROM)
    Search:
    PUSH BC
    CALL FindStatement
    POP BC
    RET NC
    JR NextLine
.endproc

;; The statement NEXT: adds the step, and goes on after the FOR unless the loop is done.
;; Errors: Variable not found, NEXT without FOR
;; Also: NEXT (SPECROM)
.proc NextLoop
    BIT NEW_VARIABLE,[IY+AssignmentFlags-ErrorNumber]
    JP NZ,VariableToAssign::NotFound
    LD HL,[AssignedVariable]
    BIT 7,[HL]
    JR Z,NotALoop                       ; it isn't a loop's variable
    INC HL
    LD [CalculatorMemory],HL            ; cells 0 to 2 are the value, the limit and the step
    RST $28
    .byte CalcOp::RECALL+0
    .byte CalcOp::RECALL+2
    .byte CalcOp::ADD
    .byte CalcOp::STORE+0
    .byte CalcOp::DELETE
    .byte CalcOp::END
    CALL TestLoop
    RET C                               ; it is done
    LD HL,[CalculatorMemory]
    LD DE,3*NUMBER_SIZE
    ADD HL,DE
    LD E,[HL]                           ; DE = the line, H = the statement; but
    INC HL
    LD D,[HL]
    INC HL
    LD H,[HL]
    EX DE,HL
    JP GoToStatement::SetTarget
    ;; Also: REPORT_1 (SPECROM)
    NotALoop:
    RST $08
    .byte ErrorCode::NEXT_WITHOUT_FOR
.endproc

;; Tests whether a loop is done: whether its value has gone past the limit, upward or, with a negative step, downward.
;; In: CalculatorMemory = the variable's value
;; Out: carry = set if it is done
;; Also: NEXT_LOOP (SPECROM)
.proc TestLoop
    RST $28                             ; limit
    .byte CalcOp::RECALL+1
    .byte CalcOp::RECALL+0              ; limit, value
    .byte CalcOp::RECALL+2              ; limit, value, step
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue Compare                ; step < 0
    .byte CalcOp::EXCHANGE              ; value, limit
    ;; Also: NEXT_1 (SPECROM)
    Compare:
    .byte CalcOp::SUBTRACT
    .byte CalcOp::GREATER_ZERO          ; above 0: past it
    CalcJumpTrue Done
    .byte CalcOp::END
    AND A
    RET
    ;; Also: NEXT_2 (SPECROM)
    Done:
    .byte CalcOp::END
    SCF
    RET
.endproc

;; The statement READ: assigns the next values of DATA. It is entered at <ReadStatement::Start>.
;; Errors: Out of DATA, and those of the expression, whose place then shows
;; Also: READ_3 (SPECROM)
.proc ReadStatement
    RST $20
    ;; Also: READ (SPECROM)
    Start:
    CALL VariableToAssign               ; the variable
    CALL IsRunning
    JR Z,Next
    RST $18
    LD [ErrorPosition],HL               ; the place in this statement
    LD HL,[DataPointer]
    LD A,[HL]
    CP ','                              ; more values follow in the same statement
    JR Z,ReadValue
    LD E,Token::DATA
    CALL FindKeyword
    JR NC,ReadValue
    ;; Also: REPORT_E (SPECROM)
    OutOfData:
    RST $08
    .byte ErrorCode::OUT_OF_DATA
    ;; Also: READ_1 (SPECROM)
    ReadValue:
    CALL AdvanceText::FromHl
    CALL AssignExpression
    RST $18
    LD [DataPointer],HL
    LD HL,[ErrorPosition]
    LD [IY+ErrorPosition+1-ErrorNumber],0
    CALL AdvanceText::ToHl              ; back to this statement
    ;; Also: READ_2 (SPECROM)
    Next:
    RST $18
    CP ','
    JR Z,ReadStatement
    CALL EndOfStatement
    RET
.endproc

;; The statement DATA: checks its values, or passes them by.
;; Also: DATA (SPECROM)
.proc DataStatement
    CALL IsRunning
    JR NZ,Skip
    ;; Also: DATA_1 (SPECROM)
    NextValue:
    CALL Evaluate
    CP ','
    CALL NZ,EndOfStatement
    RST $20
    JR NextValue
    ;; Also: DATA_2 (SPECROM)
    Skip:
    LD A,Token::DATA
.endproc

;; Goes past this statement, for DATA and DEF FN.
;; In: HL = <TextPointer>; A = the statement's keyword
;; Also: PASS_BY (SPECROM)
.proc PassBy
    LD B,A
    CPDR                                ; back to the keyword
    LD DE,2<<8                          ; the second statement from there
    JP FindStatement
.endproc

;; The statement RESTORE: the next READ takes the DATA from a line on.
;; Also: RESTORE (SPECROM)
.proc RestoreStatement
    CALL GetWord
    ;; Also: REST_RUN (SPECROM)
    ToLine:
    LD H,B
    LD L,C
    CALL FindLine
    DEC HL
    LD [DataPointer],HL
    RET
.endproc

;; The statement RANDOMIZE: sets <RandomSeed>, from the frames counted if it is given 0.
;; Also: RANDOMIZE (SPECROM)
.proc RandomizeStatement
    CALL GetWord
    LD A,B
    OR C
    JR NZ,Store
    LD BC,[FrameCounter]
    ;; Also: RAND_1 (SPECROM)
    Store:
    LD [RandomSeed],BC
    RET
.endproc

;; The statement CONTINUE: goes on where the last report was.
;; Also: CONTINUE (SPECROM)
.proc ContinueProgram
    LD HL,[ContinueLine]
    LD D,[IY+ContinueStatement-ErrorNumber]
    JR GoToStatement::SetTarget
.endproc

;; The statement GO TO: the next statement is a line's first.
;; Errors: Integer out of range
;; Also: GO_TO (SPECROM)
.proc GoToStatement
    CALL GetWord
    LD H,B
    LD L,C
    LD D,0
    LD A,H
    CP >LINE_LIMIT
    JR NC,GetWord::OutOfRange
    ;; Has the program go on at line HL, statement D.
    ;; Also: GO_TO_2 (SPECROM)
    SetTarget:
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],D
    RET
.endproc

;; The statement OUT: writes to a port.
;; Also: OUT (SPECROM)
.proc OutStatement
    CALL GetWordAndByte
    OUT [C],A
    RET
.endproc

;; The statement POKE: writes to memory.
;; Also: POKE (SPECROM)
.proc PokeStatement
    CALL GetWordAndByte
    LD [BC],A
    RET
.endproc

;; Takes an address and a byte off the calculator's stack. The byte can be from -255 to 255.
;; Out: BC = the address; A = the byte
;; Errors: Integer out of range
;; Also: TWO_PARAM (SPECROM)
.proc GetWordAndByte
    CALL GetDigitsOfPower::PopByte
    JR C,GetWord::OutOfRange
    JR Z,Positive
    NEG
    ;; Also: TWO_P_1 (SPECROM)
    Positive:
    PUSH AF
    CALL GetWord
    POP AF
    RET
.endproc

;; Takes a number from 0 to 255 off the calculator's stack.
;; Out: A = the number
;; Errors: Integer out of range
;; Also: FIND_INT1 (SPECROM)
.proc GetByte
    CALL GetDigitsOfPower::PopByte
    JR GetWord::Check
.endproc

;; Takes a number from 0 to 65535 off the calculator's stack.
;; Out: BC = the number
;; Errors: Integer out of range
;; Also: FIND_INT2 (SPECROM)
.proc GetWord
    CALL PopWord
    ;; Also: FIND_I_1 (SPECROM)
    Check:
    JR C,OutOfRange
    RET Z                               ; it isn't negative
    OutOfRange:
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc

;; The statement RUN: goes to a line, and clears the variables.
;; Also: RUN (SPECROM)
.proc RunStatement
    CALL GoToStatement
    LD BC,0
    CALL RestoreStatement::ToLine
    JR ClearStatement::WithAddress
.endproc

;; The statement CLEAR: clears the variables, the screen, and the returns of GO SUB, and sets the end of BASIC's memory.
;; Errors: RAMTOP no good
;; Also: CLEAR (SPECROM)
.proc ClearStatement
    CALL GetWord
    ;; Does it for the address in BC, or 0 for the end that there is.
    ;; Also: CLEAR_RUN (SPECROM)
    WithAddress:
    LD A,B
    OR C
    JR NZ,Clear
    LD BC,[LastRamByte]
    ;; Also: CLEAR_1 (SPECROM)
    Clear:
    PUSH BC
    LD DE,[VariablesStart]
    LD HL,[EditLine]
    DEC HL
    CALL ReclaimUpTo
    CALL ClearScreen
    LD HL,[CalculatorTop]
    LD DE,50                            ; room for the calculator and the machine's stack
    ADD HL,DE
    POP DE
    SBC HL,DE
    JR NC,Bad                           ; it is too low
    LD HL,[LastPhysicalByte]
    AND A
    SBC HL,DE
    JR NC,SetStack                      ; it isn't above the RAM
    ;; Also: REPORT_M (SPECROM)
    Bad:
    RST $08
    .byte ErrorCode::RAMTOP_NO_GOOD
    ;; Also: CLEAR_2 (SPECROM)
    SetStack:
    EX DE,HL
    LD [LastRamByte],HL
    POP DE                              ; the return to StatementDone
    POP BC                              ; the address in ErrorStack's place
    LD [HL],GOSUB_END
    DEC HL
    LD SP,HL
    PUSH BC
    LD [ErrorStack],SP
    EX DE,HL
    JP [HL]
.endproc

;; The statement GO SUB: puts the line and the next statement on the stack, below the errors' address, and goes to a
;; line.
;; Errors: Integer out of range, Out of memory
;; Also: GO_SUB (SPECROM)
.proc GoSubStatement
    POP DE                              ; the return to StatementDone
    LD H,[IY+StatementNumber-ErrorNumber]
    INC H
    EX [SP],HL                          ; HL = the errors' address
    INC SP                              ; only the statement's byte stays
    LD BC,[LineNumber]
    PUSH BC
    PUSH HL
    LD [ErrorStack],SP
    PUSH DE
    CALL GoToStatement
    LD BC,20                            ; there has to be room for 20 bytes more
.endproc

;; Tests whether there is room for more bytes, and 80 for the machine's stack.
;; In: BC = the bytes
;; Out: HL = less than 0: the room, by which the stack is above the end
;; Errors: Out of memory
;; Also: TEST_ROOM (SPECROM)
.proc TestRoom
    LD HL,[CalculatorTop]
    ADD HL,BC
    JR C,OutOfMemory
    EX DE,HL
    LD HL,80
    ADD HL,DE
    JR C,OutOfMemory
    SBC HL,SP
    RET C
    ;; Also: REPORT_4 (SPECROM)
    OutOfMemory:
    LD L,ErrorCode::OUT_OF_MEMORY
    JP ReportErrorInL
.endproc

;; Gets how much memory is free, as a number below 0. Nothing calls it, but a program can with
;; `PRINT 65536-USR 7962`.
;; Out: BC = 65536 less the free bytes
;; Also: FREE_MEM (SPECROM)
.proc GetFreeMemory
    LD BC,0
    CALL TestRoom
    LD B,H
    LD C,L
    RET
.endproc

;; The statement RETURN: goes to the statement after the last GO SUB.
;; Errors: RETURN without GOSUB
;; Also: RETURN (SPECROM)
.proc ReturnStatement
    POP BC                              ; BC = the return to StatementDone, HL = the errors' address
    POP HL
    POP DE                              ; DE = the statement and what is below it
    LD A,D
    CP GOSUB_END
    JR Z,NoGoSub
    DEC SP                              ; a GO SUB has only three bytes: one goes back
    EX [SP],HL                          ; HL = the line; the errors' address is in its place
    EX DE,HL
    LD [ErrorStack],SP
    PUSH BC
    JP GoToStatement::SetTarget
    ;; Also: REPORT_7 (SPECROM)
    NoGoSub:
    PUSH DE
    PUSH HL
    RST $08
    .byte ErrorCode::RETURN_WITHOUT_GOSUB
.endproc

;; The statement PAUSE: waits for frames, 0 for ever, or until a key goes down.
;; Also: PAUSE (SPECROM)
.proc PauseStatement
    CALL GetWord
    ;; Also: PAUSE_1 (SPECROM)
    NextFrame:
    HALT                                ; an interrupt also reads the keyboard
    DEC BC
    LD A,B
    OR C
    JR Z,Done
    LD A,B                              ; BC = $FFFF, it was 0
    AND C
    INC A
    JR NZ,TestKey
    INC BC                              ; stays 0, to wait on
    ;; Also: PAUSE_2 (SPECROM)
    TestKey:
    BIT NEW_KEY,[IY+Flags-ErrorNumber]
    JR Z,NextFrame
    ;; Also: PAUSE_END (SPECROM)
    Done:
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    RET
.endproc

;; Tests whether BREAK (CAPS SHIFT and SPACE) is down.
;; Out: carry = clear if it is
;; Also: BREAK_KEY (SPECROM)
.proc TestBreak
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET C                               ; SPACE isn't down
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    RET
.endproc

;; The statement DEF FN. While it runs, it is only passed by.
;;
;; When its syntax is checked, each argument gets room for a value, after a <Control::NUMBER>.
;; Errors: Nonsense in BASIC, Out of memory
;; Also: DEF_FN (SPECROM)
.proc DefFnStatement
    CALL IsRunning
    JR Z,Check
    LD A,Token::DEF_FN
    JP PassBy
    ;; Also: DEF_FN_1 (SPECROM)
    Check:
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    CALL IsLetter
    JR NC,TestLetter                    ; to the error
    RST $20
    CP '$'
    JR NZ,Bracket
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    RST $20
    ;; Also: DEF_FN_2 (SPECROM)
    Bracket:
    CP '('
    JR NZ,TestError
    RST $20
    CP ')'
    JR Z,CloseBracket
    ;; Also: DEF_FN_3 (SPECROM)
    NextArgument:
    CALL IsLetter
    ;; Also: DEF_FN_4 (SPECROM)
    TestLetter:
    JP NC,GetNumber::Nonsense
    EX DE,HL                            ; DE = the letter
    RST $20
    CP '$'
    JR NZ,AddRoom
    EX DE,HL                            ; DE = the `$`
    RST $20
    ;; Also: DEF_FN_5 (SPECROM)
    AddRoom:
    EX DE,HL                            ; HL = the last character of the name
    LD BC,NUMBER_SIZE+1
    CALL MakeRoom
    INC HL
    INC HL
    LD [HL],Control::NUMBER
    CP ','
    JR NZ,CloseBracket
    RST $20
    JR NextArgument
    ;; Also: DEF_FN_6 (SPECROM)
    CloseBracket:
    CP ')'
    JR NZ,TestError
    RST $20
    CP '='
    JR NZ,TestError
    RST $20
    LD A,[Flags]
    PUSH AF
    CALL Evaluate
    POP AF
    XOR [IY+Flags-ErrorNumber]          ; the expression's type has to be the function's
    AND 1<<IS_NUMBER
    ;; Also: DEF_FN_7 (SPECROM)
    TestError:
    JP NZ,GetNumber::Nonsense
    CALL EndOfStatement
.endproc

;; Returns from the routine that calls it, if the program isn't running.
;; Also: UNSTACK_Z (SPECROM)
.proc ReturnUnlessRunning
    CALL IsRunning
    POP HL                              ; the caller's return
    RET Z
    JP [HL]
.endproc
