; retrocore: style=strict

;; The routines for the kinds of operands that the table after <SyntaxOffsets> has for each statement.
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
;; In: HL = <TextPointer>
;; Errors: Nonsense
.proc EndOfStatement
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET NZ
    POP BC                              ; this return
    TestEnd:
    LD A,[HL]
    ;; The routine of the keywords that don't exist, with A = 0, so that it is always an error.
    ;; Errors: Nonsense
    NoStatement:
    CP NEWLINE
    CALL NZ,GetNumber::Nonsense
    LD A,[HL]
    ;; The statement REM: goes past the rest of the line.
    ;;
    ;; It doesn't look at the first character, as A is 0 then: a REM with nothing after it takes the next line too.
    ;; In: A = 0, or the character at <TextPointer>
    SkipLine:
    CP NEWLINE
    RET Z
    RST $20
    JR SkipLine
.endproc

;; A last operand that is a number or left out, for 0; then the statement's routine.
.proc NumberOrZero
    CP NEWLINE
    CALL NZ,GetNumber
    ;; No operand: the statement ends here, and its routine runs.
    None:
    CP A                                ; zero = set, to check the end
    ;; Operands that the statement's own routine reads. Zero is clear here, by the jump that comes to it.
    Special:
    POP BC                              ; the return to <NextItem>
    CALL Z,EndOfStatement
    EX DE,HL
    LD HL,[SyntaxPointer]
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    ;; Goes to the routine at BC, with BC = the last number, zero = set if that is 0, and HL = <TextPointer>.
    GoToRoutine:
    PUSH BC
    LD BC,[Value]
    LD A,B
    OR C
    RET
.endproc

;; A variable to assign to, which need not be there yet.
;; Out: AssignedVariable = its name in the text, if the program runs
;; Errors: Nonsense
.proc VariableToAssign
    CALL IsLetter
    JR NC,GetNumber::Nonsense
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JP Z,ReadVariable
    LD [AssignedVariable],HL
    RES RUNNING,[IY+Flags-ErrorNumber]  ; only checks its syntax: <Assign> finds it
    CALL ReadVariable
    SET RUNNING,[IY+Flags-ErrorNumber]
    RET
.endproc

;; The expression of LET, and the assignment.
;; Errors: Nonsense, and those of the expression and of <Assign>
.proc ExpressionToAssign
    POP BC                              ; the return to <NextItem>
    LD B,[IY+Flags-ErrorNumber]         ; the variable's type
    ;; Reads an expression and assigns it, with the flags in B, where <IS_NUMBER> is the type.
    WithType:
    PUSH BC
    RST $28
    POP DE
    LD BC,Assign
    LD A,[Flags]
    BIT RUNNING,A
    JR NZ,NumberOrZero::GoToRoutine
    XOR D
    AND 1<<IS_NUMBER
    CALL NZ,GetNumber::Nonsense         ; a number for a string, or a string for a number
    JR EndOfStatement::TestEnd
.endproc

;; The variable of FOR, NEXT or DIM: a letter.
;; In: A = the character; HL = its address
;; Out: AssignedVariable = its address
;; Errors: Nonsense
.proc LoopVariable
    LD [AssignedVariable],HL
    CALL IsLetter
    JR NC,GetNumber::Nonsense
    RST $18
    RET
.endproc

;; Reads a number.
;; Out: Value = the number, if the program runs
;; Errors: Nonsense
.proc GetNumber
    RST $28
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    RET NZ
    ;; Reports the character at HL as the first that isn't BASIC, unless there was one before.
    ;; In: HL = its address
    ;; Keeps: BC, DE, HL
    Nonsense:
    LD A,[ErrorPosition]
    OR [IY+ErrorPosition+1-ErrorNumber]
    RET NZ
    LD [ErrorPosition],HL
    RET
.endproc
