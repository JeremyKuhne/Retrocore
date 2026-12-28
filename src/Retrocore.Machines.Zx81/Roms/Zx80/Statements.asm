; retrocore: style=strict

;; The statements that decide where the program goes on, and RANDOMISE, PRINT, INPUT and POKE.
;;
;; Each gets the last of its numbers in BC, with zero set if that is 0, and HL = <TextPointer>.

;; The statement IF: does the statement after THEN if the number isn't 0.
.proc IfStatement
    JR NZ,GoOn
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR NZ,EndOfStatement::SkipLine      ; false: the rest of the line does nothing
    GoOn:
    JP CheckLine::RunStatement
.endproc

;; The statement FOR: starts a loop.
;;
;; The variable grows to 7 bytes: the value, the limit, and the number after this line's. The loop always runs once, as
;; only NEXT tests the limit.
;; In: BC = the first value
;; Errors: Nonsense, Out of memory
.proc ForStatement
    PUSH BC
    CALL GetNumber                      ; the limit
    POP BC
    CALL EndOfStatement
    LD HL,[Value]
    PUSH HL
    CALL Assign                         ; HL = the value's low byte
    POP BC                              ; the limit
    BIT NO_ERROR,[IY]
    RET Z
    PUSH BC
    DEC HL
    BIT 7,[HL]
    SET 7,[HL]                          ; the name of a loop's variable
    INC HL
    INC HL
    JR NZ,StoreLimit                    ; it was a loop's already
    LD BC,LOOP_SIZE-2
    INC HL
    CALL MakeRoom                       ; there is no test for room
    StoreLimit:
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,[LineNumber]
    INC DE                              ; the loop's first line is the one after this
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; The statement NEXT: adds 1, and goes on after the FOR unless the value is then above the
;; limit.
;; Errors: Variable not found, NEXT without FOR
.proc NextStatement
    LD HL,[AssignedVariable]
    CALL FindVariable
    BIT NO_ERROR,[IY]                   ; there is no such variable
    RET Z
    EX DE,HL                            ; HL = the address of the value's high byte, and DE = the value
    DEC HL
    DEC HL
    BIT 7,[HL]
    JR Z,NotALoop
    INC DE
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    EX [SP],HL                          ; HL = the limit, and the stack has the address of its high byte
    CALL Less                           ; carry = set if the limit is less than the value
    POP HL
    RET C                               ; the loop is done
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    JR GoToStatement
    NotALoop:
    RST $08
    .byte ErrorCode::NEXT_WITHOUT_FOR
.endproc

;; The statement RANDOMISE: sets <RandomSeed>, from the pictures counted if it is given 0.
.proc RandomiseStatement
    JR NZ,Store
    LD BC,[FrameCounter]
    Store:
    LD [RandomSeed],BC
    RET
.endproc

;; The statement STOP.
;; Errors: STOP
.proc StopStatement
    RST $08
    .byte ErrorCode::STOP_STATEMENT
.endproc

;; The statement CONTINUE: goes on with the line of the last report that wasn't OK, or after a STOP with the next one.
.proc ContinueStatement
    LD BC,[ContinueLine]
.endproc

;; The statement GO TO: goes on with a line, or the first one after its number.
;; In: BC = the number
;; Keeps: A, BC, DE, HL
.proc GoToStatement
    LD [LineNumber],BC
    SET GO_TO,[IY+Flags-ErrorNumber]
    RET
.endproc

;; The statement RUN: goes to a line, and clears the variables.
.proc RunStatement
    CALL GoToStatement
    JP ClearStatement
.endproc

;; The statement GO SUB: puts the number after this line's on the stack, below the return address, and goes to a line.
;; Errors: Out of memory
.proc GoSubStatement
    LD HL,[LineNumber]
    INC HL
    EX [SP],HL                          ; HL = the return to <CheckLine>'s caller
    PUSH HL
    CALL GoToStatement
    LD BC,6
.endproc

;; Tests whether there is room for more bytes, with what the machine's stack and the rest of the screen's text need.
;; In: BC = the bytes
;; Out: carry = set if there is
;; Keeps: A, BC
;; Errors: Out of memory
.proc TestRoom
    LD HL,[DisplayEnd]
    ADD HL,BC
    EX DE,HL
    LD HL,[PrintLine]
    LD H,A                              ; keeps A
    ;; Tests whether the screen's text can go on at an address.
    ;; In: DE = the address; L = the lines that are left, which have a <NEWLINE> each; H = what A has to be
    ;; Out: carry = set if it can; A = H
    ;; Keeps: BC, DE
    BelowStack:
    LD A,19                             ; bytes for the machine's stack
    ADD A,L
    LD L,A
    LD A,H
    LD H,0
    ADD HL,DE
    SBC HL,SP                           ; carry is clear
    RET C
    RST $08
    .byte ErrorCode::OUT_OF_MEMORY
.endproc

;; The statement RETURN: goes to the line after the last GO SUB.
;; Errors: RETURN without GO SUB
.proc ReturnStatement
    POP HL                              ; the return to <CheckLine>'s caller
    POP BC
    PUSH HL
    LD A,B
    CP ROM_END                          ; what <TestRam> put at the end of the stack
    JR NZ,GoToStatement
    POP HL
    PUSH BC
    PUSH HL
    RST $08
    .byte ErrorCode::RETURN_WITHOUT_GOSUB
.endproc

;; The statement PRINT.
;; In: HL = <TextPointer>
;; Errors: Out of screen, Out of memory, Nonsense, and those of the expressions
.proc PrintStatement
    LD A,[HL]
    CP NEWLINE
    JP Z,PrintNewLine                   ; nothing but the end of the line
    NextItem:
    SUB Token::COMMA
    ADC A,0                             ; 0 for a comma, and for a semicolon too, which then sets carry
    JR Z,Separator
    RST $28
    CALL PrintValue
    CALL GetCharacter
    SUB Token::COMMA
    ADC A,0
    JR Z,Separator
    CALL EndOfStatement
    JP PrintNewLine
    Separator:
    CALL NC,PrintComma
    RST $20
    CP NEWLINE
    RET Z                               ; a separator at the end: the next PRINT goes on here
    JR NextItem
.endproc

;; The statement INPUT: starts an empty line for the answer. <NewLineKey> assigns it.
;;
;; Without room for the line it goes wrong: its return address is gone from the stack by then.
;; Errors: INPUT as a command, Out of memory
.proc InputStatement
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    JR NZ,Command
    POP HL                              ; the return to <CheckLine>'s caller
    LD HL,InputFlags
    SET INPUT_MODE,[HL]
    RES INPUT_NUMERIC,[HL]
    LD A,[Flags]
    AND 1<<IS_NUMBER                    ; <INPUT_NUMERIC> has the same place
    LD BC,2                             ; the cursor and the <NEWLINE>
    JR NZ,SetType
    LD C,4                              ; two quotes as well
    SetType:
    OR [HL]
    LD [HL],A
    RST $30
    RET NC                              ; no room, and this takes a wrong word of the stack as its return
    LD [HL],NEWLINE
    LD A,C
    RRCA
    RRCA                                ; A = a quote, 1, for 4
    JR C,StoreCursor                    ; it was 2
    LD [DE],A
    DEC HL
    LD [HL],A
    StoreCursor:
    DEC HL
    LD [HL],CURSOR_CODE
    LD A,[PrintLine]
    INC A
    LD [LowerLines],A                   ; the line starts below what the program has printed
    JP ShowLowerLines::Show
    Command:
    RST $08
    .byte ErrorCode::INPUT_AS_COMMAND
.endproc

;; The statement POKE: writes the value's low byte to memory. That it is a number isn't checked.
;; In: BC = the address
.proc PokeStatement
    PUSH BC
    RST $28
    POP DE                              ; the address
    CALL EndOfStatement
    LD A,[Value]
    BIT NO_ERROR,[IY]
    RET Z
    LD [DE],A
    RET
.endproc
