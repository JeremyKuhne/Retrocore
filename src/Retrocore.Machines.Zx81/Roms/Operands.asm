; retrocore: style=strict

;; The routines for the kinds of operands that <SyntaxOffsets>'s table has for each statement.
;;
;; They return to <NextItem>, or go on to the statement's routine.

;; The routines for the kinds of operands, in the order of <SyntaxClass>, each as the distance to it from here.
OperandOffsets:
    .byte NumberOrZero::None - *        ; NONE
    .byte VariableToAssign - *          ; VARIABLE
    .byte ExpressionToAssign - *        ; EXPRESSION
    .byte NumberOrZero - *              ; NUMBER_OR_ZERO
    .byte LoopVariable - *              ; LETTER
    .byte NumberOrZero::Special - *     ; SPECIAL
    .byte GetNumber - *                 ; NUMBER

;; Checks that a statement ends here. While it runs, this only returns, and otherwise the check of the line is done.
;; Errors: Nonsense
;; Also: CHECK_END (ZX81ROM)
.proc EndOfStatement
    CALL IsRunning
    RET NZ
    POP BC                              ; this return
    ;; Also: CHECK_2 (ZX81ROM)
    TestEnd:
    LD A,[HL]
    CP NEWLINE
    RET Z
    ;; Also: REPORT_C2 (ZX81ROM)
    Error:
    JR GetNumber::Nonsense
.endproc

;; A last operand that is a number or left out, for 0; then the statement's routine.
;; Also: CLASS_3 (ZX81ROM)
.proc NumberOrZero
    CP NEWLINE
    CALL GetNumberOrZero
    ;; No operand: the statement ends here, and its routine runs.
    ;; Also: CLASS_0 (ZX81ROM)
    None:
    CP A                                ; zero = set, to check the end
    ;; Operands that the statement's own routine reads. Zero is clear here, by the jump that comes to it.
    ;; Also: CLASS_5 (ZX81ROM)
    Special:
    POP BC                              ; the return to NextItem
    CALL Z,EndOfStatement
    EX DE,HL
    LD HL,[SyntaxPointer]
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    ;; Also: CLASS_END (ZX81ROM)
    GoToRoutine:
    PUSH BC
    RET
.endproc

;; A variable to assign to, which need not be there yet.
;; Out: AssignedVariable, StringLength, AssignmentFlags = where and what it is
;; Errors: Variable not found, Subscript wrong, Nonsense
;; Also: CLASS_1 (ZX81ROM)
.proc VariableToAssign
    CALL LookUpVariable
    ;; Also: CLASS_4_2 (ZX81ROM)
    Found:
    LD [IY+AssignmentFlags-ErrorNumber],0
    JR NC,Exists
    SET NEW_VARIABLE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,Store                         ; a new one, but not in an array
    ;; Also: REPORT_2 (ZX81ROM)
    NotFound:
    RST $08
    .byte ErrorCode::NO_VARIABLE
    ;; Also: SET_STK (ZX81ROM)
    Exists:
    CALL Z,GetElement                   ; a string or an element: its parameters go on the calculator's stack
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Store
    XOR A
    CALL IsRunning
    CALL NZ,PopFive                     ; A = 1 for a whole string; DE = its text, BC = its length
    LD HL,AssignmentFlags
    OR [HL]
    LD [HL],A
    EX DE,HL                            ; HL = the text
    ;; Also: SET_STRLN (ZX81ROM)
    Store:
    LD [StringLength],BC                ; or in C, for a new one, what LookUpVariable found of its name
    LD [AssignedVariable],HL
    ;; The statement REM: does nothing.
    ;; Also: REM (ZX81ROM)
    RemStatement:
    RET
.endproc

;; The expression of LET, and the assignment.
;; Errors: Nonsense, and those of the expression and of <Assign>
;; Also: CLASS_2 (ZX81ROM)
.proc ExpressionToAssign
    POP BC                              ; the return to NextItem
    LD A,[Flags]
    ;; Reads an expression and assigns it, with the flags in A, where <IS_NUMBER> is the type.
    ;; Also: INPUT_REP (ZX81ROM)
    WithType:
    PUSH AF
    CALL Evaluate
    POP AF
    LD BC,Assign
    LD D,[IY+Flags-ErrorNumber]
    XOR D
    AND 1<<IS_NUMBER
    JR NZ,GetNumber::Nonsense           ; a number for a string, or a string for a number
    BIT RUNNING,D
    JR NZ,NumberOrZero::GoToRoutine
    JR EndOfStatement::TestEnd
.endproc

;; The variable of FOR or NEXT: a letter.
;; Errors: Nonsense
;; Also: CLASS_4 (ZX81ROM)
.proc LoopVariable
    CALL LookUpVariable
    PUSH AF
    LD A,C
    OR $9F                              ; the kind in bits 5 and 6
    INC A
    JR NZ,GetNumber::Nonsense           ; it isn't a number's with one letter
    POP AF
    JR VariableToAssign::Found
.endproc

;; Reads a number.
;; Out: CalculatorStack = the number, if the program runs; A = the next character
;; Errors: Nonsense
;; Also: CLASS_6 (ZX81ROM)
.proc GetNumber
    CALL Evaluate
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    RET NZ
    ;; Also: REPORT_C (ZX81ROM)
    Nonsense:
    RST $08
    .byte ErrorCode::NONSENSE
.endproc

;; Reads a number, or gives a 0 at the statement's end.
;; In: zero = set at the end
;; Out: CalculatorStack = the number, if the program runs
;; Also: NO_TO_STK (ZX81ROM)
.proc GetNumberOrZero
    JR NZ,GetNumber
    CALL IsRunning
    RET Z
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    RET
.endproc

;; Tests whether the program runs, or its syntax is being checked.
;; Out: zero = clear if it runs
;; Keeps: A, BC, DE, HL
;; Also: SYNTAX_Z (ZX81ROM)
.proc IsRunning
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET
.endproc
