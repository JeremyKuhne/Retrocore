; retrocore: style=strict

;; Statements that this ROM does itself: IF, FOR, READ, DATA, RUN, CLEAR, GO SUB, RETURN, DEF FN and the 128's MOVE. The
;; others are in modules of their own, such as `Statements128More.asm` and `ListStatements.asm`.

;; The statement IF.
.proc IfStatement
    POP BC                              ; the return to <StatementDone>
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,GoOn
    LD HL,[CalculatorTop]
    LD DE,-NUMBER_SIZE & $FFFF
    ADD HL,DE
    LD [CalculatorTop],HL
    CallBasic Basic48::IsZero           ; HL = the number
    JP C,RemStatement::EndOfLine        ; it is 0: the rest of the line is left out
    GoOn:
    JP NextStatement::Statement
.endproc

;; The statement FOR.
;; Errors: FOR without NEXT, Nonsense in BASIC
.proc ForStatement
    CP Token::STEP
    JR NZ,NoStep
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    JR HaveStep
    NoStep:
    CALL EndOfStatement
    LD HL,[CalculatorTop]               ; the number 1
    LD [HL],0
    INC HL
    LD [HL],0
    INC HL
    LD [HL],1
    INC HL
    LD [HL],0
    INC HL
    LD [HL],0
    INC HL
    LD [CalculatorTop],HL
    HaveStep:
    CallBasic Basic48::ForStatementReorder
    RET
.endproc

;; Goes on with the next variable of READ.
.proc NextReadItem
    RST $20
    ;; The statement READ.
    ;; Errors: Out of DATA, and those of the expressions
    Start:
    CALL GetVariable
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,TestMore
    RST $18
    LD [ErrorPosition],HL
    LD HL,[DataPointer]                 ; the comma before the item, or where the search starts
    LD A,[HL]
    CP ','
    JR Z,HaveData
    LD E,Token::DATA
    CallBasic Basic48::FindKeyword
    JR NC,HaveData
    CALL RaiseError
    .byte ErrorCode::OUT_OF_DATA
    HaveData:
    INC HL
    LD [TextPointer],HL
    LD A,[HL]
    CallBasic Basic48::AssignExpression
    RST $18
    LD [DataPointer],HL
    LD HL,[ErrorPosition]
    LD [IY+ErrorPosition+1-ErrorNumber],0 ; it was only used for this
    LD [TextPointer],HL
    LD A,[HL]
    TestMore:
    RST $18
    CP ','
    JR Z,NextReadItem
    CALL EndOfStatement
    RET
.endproc

;; The statement DATA: checks its expressions, or goes past them.
.proc DataStatement
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR NZ,Running
    Next:
    CallBasic Basic48::Evaluate
    CP ','
    CALL NZ,EndOfStatement
    RST $20
    JR Next
    Running:
    LD A,Token::DATA
    PassBy:
    CallBasic Basic48::PassBy
    RET
.endproc

;; The statement RUN.
.proc RunStatement
    CallBasic Basic48::GoToStatement
    LD BC,0                         ; RESTORE 0
    CallBasic Basic48::RestoreStatementToLine
    JR ClearStatement::WithTop          ; CLEAR 0
.endproc

;; The statement CLEAR.
;; Errors: RAMTOP no good
.proc ClearStatement
    CallBasic Basic48::GetWord
    ;; Clears the variables, the screen and the stack, with the RAM's end at BC, or where it was if that is 0.
    WithTop:
    LD A,B
    OR C
    JR NZ,HaveTop
    LD BC,[LastRamByte]
    HaveTop:
    PUSH BC
    LD DE,[VariablesStart]
    LD HL,[EditLine]
    DEC HL
    CallBasic Basic48::ReclaimUpTo
    CallBasic Basic48::ClearScreen
    LD HL,[CalculatorTop]
    LD DE,50                            ; as much as the stack needs at least
    ADD HL,DE
    POP DE
    SBC HL,DE
    JR NC,NoGood
    LD HL,[LastPhysicalByte]
    AND A
    SBC HL,DE
    JR NC,SetTop
    NoGood:
    CALL RaiseError
    .byte ErrorCode::RAMTOP_NO_GOOD
    SetTop:
    LD [LastRamByte],DE
    POP DE                              ; <StatementDone>
    POP HL                              ; <HandleError>
    POP BC                              ; <GOSUB_END>, or the line's number of the last GO SUB
    LD SP,[LastRamByte]
    INC SP
    PUSH BC
    PUSH HL
    LD [ErrorStack],SP
    PUSH DE
    RET
.endproc

;; The statement GO SUB.
;; Errors: Out of memory
.proc GoSubStatement
    POP DE                              ; <StatementDone>
    LD H,[IY+StatementNumber-ErrorNumber]
    INC H
    EX [SP],HL                          ; HL = <HandleError>
    INC SP                              ; the statement takes one byte
    LD BC,[LineNumber]
    PUSH BC
    PUSH HL
    LD [ErrorStack],SP
    PUSH DE
    CallBasic Basic48::GoToStatement
    LD BC,20
    CallBasic Basic48::TestRoom
    RET
.endproc

;; The statement RETURN.
;; Errors: RETURN without GOSUB
.proc ReturnStatement
    POP BC                              ; <StatementDone>
    POP HL                              ; <HandleError>
    POP DE                              ; E and the byte after it are the line's number, or D is <GOSUB_END>
    LD A,D
    CP GOSUB_END
    JR Z,NoGoSub
    DEC SP
    EX [SP],HL
    EX DE,HL
    LD [ErrorStack],SP
    PUSH BC
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],D
    RET
    NoGoSub:
    PUSH DE
    PUSH HL
    CALL RaiseError
    .byte ErrorCode::RETURN_WITHOUT_GOSUB
.endproc

;; The statement DEF FN: checks it, or goes past it.
.proc DefFnStatement
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,OnlySyntax
    LD A,Token::DEF_FN
    JP DataStatement::PassBy
    OnlySyntax:
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    CallBasic Basic48::IsLetter
    JR NC,HaveArgument
    RST $20
    CP '$'
    JR NZ,TestBracket
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    RST $20
    TestBracket:
    CP '('
    JR NZ,Nonsense
    RST $20
    CP ')'
    JR Z,ArgumentsDone
    NextArgument:
    CallBasic Basic48::IsLetter
    HaveArgument:
    JP NC,GetNumber::Nonsense
    EX DE,HL
    RST $20
    CP '$'
    JR NZ,MakeRoom
    EX DE,HL
    RST $20
    MakeRoom:
    EX DE,HL
    LD BC,1+NUMBER_SIZE                 ; for the argument's value
    CallBasic Basic48::MakeRoom
    INC HL
    INC HL
    LD [HL],Control::NUMBER
    CP ','
    JR NZ,ArgumentsDone
    RST $20
    JR NextArgument
    ArgumentsDone:
    CP ')'
    JR NZ,Nonsense
    RST $20
    CP '='
    JR NZ,Nonsense
    RST $20
    LD A,[Flags]                        ; the function's kind
    PUSH AF
    CallBasic Basic48::Evaluate
    POP AF
    XOR [IY+Flags-ErrorNumber]
    AND $40
    Nonsense:
    JP NZ,GetNumber::Nonsense
    CALL EndOfStatement
.endproc

.if MODEL = MODEL_PLUS3

;; The 128's statement MOVE, which does nothing. Nothing comes here: +3 BASIC has its own.
.proc MoveStatement128
    RET
.endproc

.else

;; The statement MOVE: does nothing.
.proc MoveStatement
    RET
.endproc

.endif
