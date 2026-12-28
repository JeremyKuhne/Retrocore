; retrocore: style=strict

;; The statements that decide where the program goes on, and POKE, INPUT, FAST, SLOW and PAUSE.

;; The statement IF: does the statement after THEN if the number isn't 0.
;; Also: IF (ZX81ROM)
.proc IfStatement
    CALL IsRunning
    JR Z,GoOn
    RST $28
    .byte CalcOp::DELETE                ; off the stack; DE is still its address
    .byte CalcOp::END
    LD A,[DE]
    AND A
    RET Z                               ; 0: false
    ;; Also: IF_END (ZX81ROM)
    GoOn:
    JP CheckLine::RunStatement
.endproc

;; The statement FOR: starts a loop.
;;
;; The variable grows to 17 bytes after its name: the value, the limit, the step, and the number after this line's. If
;; the loop isn't to run at all, it looks for its NEXT, and goes on after that.
;; In: CalculatorStack = the first value and the limit; A = the next character
;; Errors: Out of memory, Nonsense
;; Also: FOR (ZX81ROM)
.proc ForStatement
    CP Token::STEP
    JR NZ,StepOfOne
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    JR Reorder
    ;; Also: USE_ONE (ZX81ROM)
    StepOfOne:
    CALL EndOfStatement
    RST $28
    .byte CalcOp::ONE
    .byte CalcOp::END
    ;; Also: REORDER (ZX81ROM)
    Reorder:
    RST $28                             ; first, limit, step
    .byte CalcOp::STORE+0               ; memory 0 = the step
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
    SLA C                               ; 12 more bytes
    CALL MakeOneSpace::MakeRoom
    INC HL
    ;; Also: LMT (ZX81ROM)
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
    INC DE
    LD [HL],E
    INC HL
    LD [HL],D
    CALL TestLoop
    RET NC                              ; the loop runs
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    RET NZ                              ; a command has no lines after it

    ; It doesn't run: looks for NEXT with the same letter.
    LD B,[IY+StringLength-ErrorNumber]
    RES 6,B                             ; the name's letter
    LD HL,[NextProgramLine]
    ;; Also: NXTLIN_NO (ZX81ROM)
    NextLine:
    LD A,[HL]
    AND $C0
    JR NZ,NextFound                     ; there is none: the program ends
    PUSH BC
    CALL FindNext
    POP BC
    INC HL
    INC HL
    INC HL
    CALL AdvanceText::SkipCursor
    RST $18
    CP Token::NEXT
    EX DE,HL
    JR NZ,NextLine
    EX DE,HL
    RST $20
    EX DE,HL
    CP B
    JR NZ,NextLine
    ;; Also: FOR_END (ZX81ROM)
    NextFound:
    LD [NextProgramLine],HL
    RET
.endproc

;; The statement NEXT: adds the step, and goes on after the FOR unless the loop is done.
;; Errors: Variable not found, NEXT without FOR
;; Also: NEXT (ZX81ROM)
.proc NextStatement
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
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JR ContStatement::GoToLine
    ;; Also: REPORT_1 (ZX81ROM)
    NotALoop:
    RST $08
    .byte ErrorCode::NEXT_WITHOUT_FOR
.endproc

;; Tests whether a loop is done: whether its value has gone past the limit, upward or, with a negative step, downward.
;; In: CalculatorMemory = the variable's value
;; Out: carry = set if it is done
;; Also: NEXT_LOOP (ZX81ROM)
.proc TestLoop
    RST $28
    .byte CalcOp::RECALL+1              ; limit
    .byte CalcOp::RECALL+0              ; limit, value
    .byte CalcOp::RECALL+2              ; limit, value, step
    .byte CalcOp::LESS_ZERO             ; step < 0
    CalcJumpTrue Compare
    .byte CalcOp::EXCHANGE              ; value, limit
    ;; Also: LMT_V_VAL (ZX81ROM)
    Compare:
    .byte CalcOp::SUBTRACT
    .byte CalcOp::GREATER_ZERO          ; above 0: past it
    CalcJumpTrue Done
    ;; Also: GOTO_2 (ZX81ROM)
    NotDone:
    .byte CalcOp::END
    AND A
    RET
    ;; Also: IMPOSS_ (ZX81ROM)
    Done:
    .byte CalcOp::END
    SCF
    RET
.endproc

;; The statement RAND: sets <RandomSeed>, from the frames counted if it is given 0.
;; Also: RAND (ZX81ROM)
.proc RandStatement
    CALL GetWord
    LD A,B
    OR C
    JR NZ,Store
    LD BC,[FrameCounter]
    ;; Also: SET_SEED (ZX81ROM)
    Store:
    LD [RandomSeed],BC
    RET
.endproc

;; The statement CONT: goes on with the line of the last report.
;; Also: CONT (ZX81ROM)
.proc ContStatement
    LD HL,[ContinueLine]
    JR GoToLine
    ;; The statement GOTO: goes on with a line, or the first one after its number.
    ;; Errors: Integer out of range
    ;; Also: GOTO (ZX81ROM)
    GoToStatement:
    CALL GetWord
    LD H,B
    LD L,C
    ;; Has the program go on at line HL.
    GoToLine:
    LD A,H
    CP >LINE_LIMIT
    JR NC,GetWord::OutOfRange
    CALL FindLine
    LD [NextProgramLine],HL
    RET
.endproc

;; The statement POKE: writes to memory a byte from -255 to 255.
;; Errors: Integer out of range
;; Also: POKE (ZX81ROM)
.proc PokeStatement
    CALL PopByte
    JR C,GetWord::OutOfRange
    JR Z,Store
    NEG
    ;; Also: POKE_SAVE (ZX81ROM)
    Store:
    PUSH AF
    CALL GetWord
    POP AF
    BIT NO_ERROR,[IY]
    RET Z                               ; it never returns here, as there was no error
    LD [BC],A
    RET
.endproc

;; Takes a number from 0 to 65535 off the calculator's stack.
;; Out: BC = the number
;; Errors: Integer out of range
;; Also: FIND_INT_ (ZX81ROM)
.proc GetWord
    CALL PopWord
    JR C,OutOfRange
    RET Z                               ; it isn't negative
    ;; Also: REPORT_B (ZX81ROM)
    OutOfRange:
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc

;; The statement RUN: goes to a line, and clears the variables.
;; Also: RUN (ZX81ROM)
.proc RunProgram
    CALL ContStatement::GoToStatement
    JP ClearStatement
.endproc

;; The statement GOSUB: puts the number after this line's on the stack, below the return address, and goes to a line.
;; Errors: Integer out of range, Out of memory
;; Also: GOSUB (ZX81ROM)
.proc GoSubStatement
    LD HL,[LineNumber]
    INC HL
    EX [SP],HL                          ; HL = the return to RunLine's caller
    PUSH HL
    LD [ErrorStack],SP
    CALL ContStatement::GoToStatement
    LD BC,6
    ;; Tests whether there is room for more bytes, and 36 for the machine's stack.
    ;; In: BC = the bytes
    ;; Out: HL = less than 0: the room, by which the stack is above the end
    ;; Errors: Out of memory
    ;; Also: TEST_ROOM (ZX81ROM)
    TestRoom:
    LD HL,[CalculatorTop]
    ADD HL,BC
    JR C,OutOfMemory
    EX DE,HL
    LD HL,36
    ADD HL,DE
    SBC HL,SP
    RET C
    ;; Also: REPORT_4 (ZX81ROM)
    OutOfMemory:
    LD L,ErrorCode::OUT_OF_MEMORY
    JP ReportErrorInL
.endproc

;; The statement RETURN: goes to the line after the last GOSUB.
;; Errors: RETURN without GOSUB
;; Also: RETURN (ZX81ROM)
.proc ReturnStatement
    POP HL                              ; the return to RunLine's caller
    EX [SP],HL                          ; HL = the line, and the return is in its place
    LD A,H
    CP END_OF_STACK
    JR Z,NoGoSub
    LD [ErrorStack],SP
    JR ContStatement::GoToLine
    ;; Also: REPORT_7 (ZX81ROM)
    NoGoSub:
    EX [SP],HL
    PUSH HL
    RST $08
    .byte ErrorCode::RETURN_WITHOUT_GOSUB
.endproc

;; The statement INPUT: starts an empty line for the answer. <NewLineKey> assigns it.
;; Errors: INPUT as a command, Out of memory
;; Also: INPUT (ZX81ROM)
.proc InputStatement
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    JR NZ,Command
    .if VERSION != VERSION_1
    CALL ClearStatement::ClearWorkspace
    .endif
    LD HL,AssignmentFlags
    SET INPUT_MODE,[HL]
    RES INPUT_NUMERIC,[HL]
    LD A,[Flags]
    AND 1<<IS_NUMBER                    ; <INPUT_NUMERIC> has the same place
    LD BC,2                             ; the cursor and the <NEWLINE>
    JR NZ,SetType
    LD C,4                              ; two quotes as well
    ;; Also: PROMPT (ZX81ROM)
    SetType:
    OR [HL]
    LD [HL],A
    RST $30
    LD [HL],NEWLINE
    LD A,C
    RRCA                                ; carry = set for 2
    RRCA
    JR C,StoreCursor
    LD A,'"'
    LD [DE],A
    DEC HL
    LD [HL],A
    ;; Also: ENTER_CUR (ZX81ROM)
    StoreCursor:
    DEC HL
    LD [HL],CURSOR_CODE
    LD HL,[PrintColumn]                 ; the place for PRINT goes there until the answer is assigned
    LD [SyntaxPointer],HL
    POP HL                              ; the return to RunLine's caller
    JP EditInput::Lower
    ;; Also: REPORT_S (ZX81ROM)
    Command:
    RST $08
    .byte ErrorCode::INPUT_AS_COMMAND
.endproc

;; The statement FAST: shows no picture while the program runs.
;; Also: FAST (ZX81ROM)
.proc FastStatement
    CALL SetFast
    RES SLOW_WANTED,[IY+DisplayFlags-ErrorNumber]
    RET
.endproc

;; The statement SLOW: shows the picture while the program runs.
;; Also: SLOW (ZX81ROM)
.proc SlowStatement
    SET SLOW_WANTED,[IY+DisplayFlags-ErrorNumber]
    JP RestoreSpeed
.endproc

;; The statement PAUSE: shows the picture for frames, or until a key goes down.
;;
;; The versions of the ROM end it in different ways: bit 7 of <FrameCounter>'s high byte has to be set again, for the
;; counting to go on without an end.
;; Errors: Integer out of range
;; Also: PAUSE (ZX81ROM)
.proc PauseStatement
    CALL GetWord
    CALL SetFast
    LD H,B
    LD L,C
    CALL ShowPictures::CountFrame
    .if VERSION = VERSION_1
    CALL RestoreSpeed
    SET 7,[IY+FrameCounter+1-ErrorNumber]
    .elseif VERSION = VERSION_3
    CALL RestoreSpeed
    LD [IY+FrameCounter+1-ErrorNumber],$FF
    .else
    LD [IY+FrameCounter+1-ErrorNumber],$FF
    CALL RestoreSpeed
    .endif
    JR TestBreak::ForgetKey
.endproc

;; Tests whether BREAK, the key SPACE, is down.
;; Out: carry = clear if it is; A = $FF
;; Keeps: BC, DE, HL
;; Also: BREAK_1 (ZX81ROM)
.proc TestBreak
    LD A,SPACE_ROW
    IN A,[KeyboardPort]
    RRA
    ;; Forgets the key that was down, so that one has to go up before the next counts.
    ;; Out: A = $FF
    ;; Keeps: BC, DE, HL, carry
    ;; Also: D_BOUNCE (ZX81ROM)
    ForgetKey:
    RES KEY_PRESSED,[IY+DisplayFlags-ErrorNumber]
    LD A,$FF
    LD [Debounce],A
    RET
.endproc
