; retrocore: style=strict

;; The routines for the kinds of operands that <SyntaxOffsets>'s table has for each statement.
;;
;; They return to the loop of <NextStatement> for the next item, or go on to the statement's routine.

;; The routines for the kinds of operands, in the order of <SyntaxClass>, each as the distance to it from here.
OperandOffsets:
    .byte NumberOrZero::None - *        ; SyntaxClass::NONE
    .byte VariableToAssign - *          ; SyntaxClass::VARIABLE
    .byte ExpressionToAssign - *        ; SyntaxClass::EXPRESSION
    .byte NumberOrZero - *              ; SyntaxClass::NUMBER_OR_ZERO
    .byte LoopVariable - *              ; SyntaxClass::LETTER
    .byte NumberOrZero::Special - *     ; SyntaxClass::SPECIAL
    .byte GetNumber - *                 ; SyntaxClass::NUMBER
    .byte PermanentColor - *            ; SyntaxClass::COLOR
    .byte GetTwoNumbers - *             ; SyntaxClass::TWO_NUMBERS
    .byte ColorsAndPoint - *            ; SyntaxClass::COLORS_AND_POINT
    .byte GetString - *                 ; SyntaxClass::STRING
    .byte TapeOperands - *              ; SyntaxClass::TAPE

;; A last operand that is a number or left out, for 0; then the statement's routine.
;; Also: CLASS_03 (SPECROM)
.proc NumberOrZero
    CALL GetNumberOrZero
    ;; No operand: the statement ends here, and its routine runs.
    ;; Also: CLASS_00 (SPECROM)
    None:
    CP A                                ; zero = set, to check the end
    ;; Operands that the statement's own routine reads. Zero is clear here, by the jump that comes to it.
    ;; Also: CLASS_05 (SPECROM)
    Special:
    POP BC                              ; the return to NextItem
    CALL Z,EndOfStatement
    EX DE,HL
    ;; Also: JUMP_C_R (SPECROM)
    GoToRoutine:
    LD HL,[SyntaxPointer]
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL                            ; DE goes back to HL
    PUSH BC
    RET
.endproc

;; A variable to assign to, which need not be there yet.
;; Out: AssignedVariable, StringLength, AssignmentFlags = where and what it is
;; Errors: Variable not found, Subscript wrong, Nonsense in BASIC
;; Also: CLASS_01 (SPECROM)
.proc VariableToAssign
    CALL LookUpVariable
    ;; Also: VAR_A_1 (SPECROM)
    Found:
    LD [IY+AssignmentFlags-ErrorNumber],0
    JR NC,Exists
    SET NEW_VARIABLE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,Store                         ; a new one, but not in an array
    NotFound:
    RST $08
    .byte ErrorCode::NO_VARIABLE
    ;; Also: VAR_A_2 (SPECROM)
    Exists:
    CALL Z,GetElement                   ; a string or an element; a string goes on the calculator's stack
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Store
    XOR A
    CALL IsRunning
    CALL NZ,PopFive                     ; A = 1 for a whole string; DE = its text, BC = its length
    LD HL,AssignmentFlags
    OR [HL]
    LD [HL],A
    EX DE,HL                            ; HL = the text
    ;; Also: VAR_A_3 (SPECROM)
    Store:
    LD [StringLength],BC                ; or in C, for a new one, what LookUpVariable found of its name
    LD [AssignedVariable],HL
    RET
.endproc

;; The expression of LET, and the assignment.
;; Also: CLASS_02 (SPECROM)
.proc ExpressionToAssign
    POP BC                              ; the return to NextItem
    CALL AssignExpression
    CALL EndOfStatement
    RET
.endproc

;; Reads an expression of the type of <AssignedVariable>, and assigns it if the program runs.
;; Errors: Nonsense in BASIC
;; Also: VAL_FET_1 (SPECROM)
.proc AssignExpression
    LD A,[Flags]
    ;; Goes on with the flags in A, where <IS_NUMBER> is the type.
    ;; Also: VAL_FET_2 (SPECROM)
    WithType:
    PUSH AF
    CALL Evaluate
    POP AF
    LD D,[IY+Flags-ErrorNumber]
    XOR D
    AND 1<<IS_NUMBER
    JR NZ,GetNumber::Nonsense           ; a number for a string, or a string for a number
    BIT RUNNING,D
    JP NZ,Assign
    RET
.endproc

;; The variable of FOR or NEXT: a letter.
;; Errors: Nonsense in BASIC
;; Also: CLASS_04 (SPECROM)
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

;; Goes past a character, and reads two numbers.
;; Also: NEXT_2NUM (SPECROM)
.proc NextTwoNumbers
    RST $20
.endproc

;; Reads two numbers with a comma between.
;; Out: CalculatorStack = the two, if the program runs
;; Errors: Nonsense in BASIC
;; Also: EXPT_2NUM (SPECROM), CLASS_08 (SPECROM)
.proc GetTwoNumbers
    CALL GetNumber
    CP ','
    JR NZ,GetNumber::Nonsense
    RST $20
.endproc

;; Reads a number.
;; Out: CalculatorStack = the number, if the program runs; A = the next character
;; Errors: Nonsense in BASIC
;; Also: EXPT_1NUM (SPECROM), CLASS_06 (SPECROM)
.proc GetNumber
    CALL Evaluate
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    RET NZ
    ;; Also: REPORT_C (SPECROM)
    Nonsense:
    RST $08
    .byte ErrorCode::NONSENSE
.endproc

;; Reads a string.
;; Out: CalculatorStack = the string, if the program runs; A = the next character
;; Errors: Nonsense in BASIC
;; Also: EXPT_EXP (SPECROM), CLASS_0A (SPECROM)
.proc GetString
    CALL Evaluate
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    RET Z
    JR GetNumber::Nonsense
.endproc

;; The statements INK, PAPER, FLASH, BRIGHT, INVERSE and OVER: change a permanent color.
;; Errors: Nonsense in BASIC, Invalid colour
;; Also: PERMS (SPECROM), CLASS_07 (SPECROM)
.proc PermanentColor
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    CALL NZ,SetTemporaryColors          ; running: from the permanent ones
    POP AF                              ; the return to NextItem
    LD A,[SyntaxPointer]                ; its low byte
    SUB <(InkSyntax+1)-Token::INK       ; A = the keyword
    CALL TakeTemporaryColor::Send
    CALL EndOfStatement
    LD HL,[TemporaryColors]
    LD [PermanentColors],HL

    ; Each temporary flag goes to the place of its permanent one.
    LD HL,PrintFlags
    LD A,[HL]
    RLCA
    XOR [HL]
    AND %10101010
    XOR [HL]
    LD [HL],A
    RET
.endproc

;; The operands of PLOT, DRAW and CIRCLE: colors, each with a `;` or `,` after it, and two numbers.
;;
;; The paper, the brightness and the flashing stay as they are on the screen, but for those given here.
;; Also: CLASS_09 (SPECROM)
.proc ColorsAndPoint
    CALL IsRunning
    JR Z,Read
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    CALL SetTemporaryColors
    LD HL,TemporaryMask
    LD A,[HL]
    OR $FF-INK_BITS
    LD [HL],A
    RES PAPER9_TEMPORARY,[IY+PrintFlags-ErrorNumber]
    RST $18
    ;; Also: CL_09_1 (SPECROM)
    Read:
    CALL NextTemporaryColor::TakeTemporaryColors
    JR GetTwoNumbers
.endproc

;; The operands of SAVE, LOAD, VERIFY and MERGE.
;; Also: CLASS_0B (SPECROM)
.proc TapeOperands
    JP TapeStatement
.endproc

;; Reads a number, or gives a 0 at the statement's end.
;; Out: CalculatorStack = the number, if the program runs
;; Also: FETCH_NUM (SPECROM)
.proc GetNumberOrZero
    CP Control::ENTER
    JR Z,Zero
    CP ':'
    JR NZ,GetNumber
    ;; Also: USE_ZERO (SPECROM)
    Zero:
    CALL IsRunning
    RET Z
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    RET
.endproc
