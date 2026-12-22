; retrocore: style=strict
;; MBASIC 5.21: THE FORMULA EVALUATOR
;;
;; Evaluates expressions into the floating accumulator (the FAC, at <AccumulatorLow>, with its type in <ValueType>),
;; and holds the functions and statements that sit beside it in Microsoft's source: user functions (DEF FN, FN,
;; DEF USR, USR), VARPTR, INP, OUT, WAIT and WIDTH, and the <EvaluateByte> family that turns an expression into a byte
;; or an integer. It corresponds to GW-BASIC's GWEVAL.ASM, routine for routine and in the same order, without
;; GW-BASIC's DEF SEG and PC hardware functions; Level2.asm has the Z80 form of much of it.
;;
;; - <EvaluateExpression> evaluates an expression by operator precedence. <EvaluateExpression::NextOperand> calls
;;   <EvaluateOperand> for an operand, then looks at the operator after it: one that binds tighter than the pending
;;   one (<OperatorPrecedence>) pushes the left operand with the address of its routine (<ApplyOperator>,
;;   <PushPowerOperand>'s <RaiseToPower>, <PushIntegerOperand>'s <ApplyIntegerLogic> or <FinishRelation>'s
;;   <ApplyRelation>) and evaluates the right operand at its own precedence; one that does not returns, so the pending
;;   operator is applied first.
;; - <ApplyOperator> brings the two operands of an arithmetic or comparison operator to one type and dispatches
;;   through <IntegerOperators>, <SingleOperators> or <DoubleOperators>. <ApplyIntegerLogic> applies the integer
;;   operators AND, OR, XOR, EQV, IMP, MOD and \.
;; - <EvaluateOperand> evaluates one operand: a number, a variable, a string, unary minus and NOT, &H and &O
;;   constants, ERR, ERL, VARPTR, a function through <CallFunction> and <FunctionTable>, or an expression in
;;   parentheses (<EvaluateParenthesized>).
;; - <CallUserFunction> calls a user function: it saves the current parameter block, binds the arguments to the
;;   parameters in a new one (<NewParameters>, then <ActiveParameters>) and evaluates the definition's formula.
;;
;; Runs at $19F7-$2083. <EvaluateExpression>, <EvaluateAfterParenthesis>, <TestValueType>, <EvaluateByte> and
;; <ConvertToByte> are used throughout the interpreter.

;; Requires an equal sign, then evaluates the expression after it.
;;
;; In:    HL = the text, at the equal sign
;; Out:   HL = the text after the expression, AccumulatorLow = the value, ValueType = its type
;; Errors: SN without the equal sign
;; Also: FRMEQL (GWBAS)
.proc EvaluateAfterEqual
    CALL CheckCharacter
    .byte TOKEN_EQUAL               ; the = token
    JP EvaluateExpression
.endproc

;; Requires an opening parenthesis, then evaluates the expression after it.
;;
;; In:    HL = the text, at the parenthesis
;; Out:   HL = the text after the expression, AccumulatorLow = the value, ValueType = its type
;; Errors: SN without the parenthesis
;; Also: FRMPRN (GWBAS)
.proc EvaluateAfterParenthesis
    CALL CheckCharacter
    .byte '('
.endproc

;; Evaluates the expression at HL into the FAC.
;;
;; In:    HL = the text, at the expression
;; Out:   HL = the text after the expression, AccumulatorLow = the value, ValueType = its type: 2 integer, 3 string
;;   (<AccumulatorLow> = its descriptor), 4 single, 8 double
;; Errors: MO without an operand, SN, TM, OV and the errors of the functions called
;; Entry: AfterCharacter = HL at the character before the expression,
;;   NextOperand = evaluates only the operators that bind tighter than the precedence in D
;; Also: FRMEVL (GWBAS)
.proc EvaluateExpression
    DEC HL                          ; EvaluateOperand reads the character after HL
    ;; Also: FRMCHK (GWBAS)
    AfterCharacter:
    LD D,$00                        ; any operator binds tighter than 0
    ;; Also: LPOPER (GWBAS)
    NextOperand:
    PUSH DE                         ; keep the pending operator's precedence
    LD C,$01                        ; room for the recursion
    CALL CheckStackRoom
    CALL EvaluateOperand            ; the operand
    XOR A                           ; overflow messages again (a built-in function sets it)
    LD [OverflowPrint],A
.endproc

;; Goes on with an expression after an operand: keeps the text pointer, then applies the next operator.
;;
;; <JoinStrings> (Strings.asm) has <MakeTemporary> return here with the joined string, as an operand of its own.
;;
;; In:    HL = the text after the operand
;; Also: TSTOP (GWBAS)
.proc ContinueExpression
    LD [Work2],HL
.endproc

;; Applies the operator after an operand, or returns at the end of the expression.
;;
;; An operator that binds no tighter than the pending one in B returns, so that the caller applies the
;; pending one first. Relations go to <ReadRelations>, and + of two strings to <JoinStrings>.
;;
;; In:    Work2 = the text after the operand, the pending precedence on the stack
;; Out:   HL = the text at the character that ended the expression, Work3 = the same
;; Also: RETAOP (GWBAS)
.proc ApplyNextOperator
    LD HL,[Work2]                   ; HL = the text after the operand
    POP BC                          ; B = the pending precedence
    LD A,[HL]
    LD [Work3],HL
    CP TOKEN_GREATER                ; below >: not an operator
    RET C
    CP TOKEN_PLUS                   ; > = <: a relation, below +
    JP C,ReadRelations
    SUB TOKEN_PLUS                  ; E = the operator, 0 for +
    LD E,A
    JP NZ,DeferOperator
    LD A,[ValueType]                ; + of a string joins strings
    CP $03
    LD A,E
    JP Z,JoinStrings
.endproc

;; Applies an arithmetic or logical operator, if it binds tighter than the pending one.
;;
;; Pushes the address of <ApplyNextOperator>, then the left operand as the operator needs it, and evaluates the right
;; one. An operator that does not bind tighter returns at once, unapplied.
;;
;; In:    A, E = the operator, from 0 for + to 11 for \, B = the pending precedence, HL = the text at the operator
;; Also: NTPLUS (GWBAS)
.proc DeferOperator
    CP $0C                          ; past \: not an operator
    RET NC
    LD HL,OperatorPrecedence
    LD D,$00
    ADD HL,DE
    LD A,B                          ; A = the pending precedence
    LD D,[HL]                       ; D = this operator's
    CP D                            ; binds no tighter: apply the pending one first
    RET NC
    PUSH BC                         ; keep the pending precedence
    LD BC,ApplyNextOperator         ; come back there after applying it
    PUSH BC
    LD A,D
    CP $7F                          ; ^ works in single precision
    JP Z,PushPowerOperand
    CP $51                          ; AND, OR, XOR, EQV and IMP in integers,
    JP C,PushIntegerOperand
    AND $FE                         ; and so do MOD (122) and \ (123)
    CP $7A
    JP Z,PushIntegerOperand
.endproc

;; Pushes the FAC as an operator's left operand, then evaluates the right one and applies them at <ApplyOperator>.
;;
;; The value is pushed in the FAC's order, then the type and operator as one word.
;;
;; In:    D = the operator's precedence, E = the operator
;; Errors: TM for a string
;; Entry: PushType = pushes the type and operator, with A the type less 3
;; Also: NUMREL (GWBAS)
.proc PushNumber
    LD HL,AccumulatorLow
    LD A,[ValueType]
    SUB $03                         ; zero for a string,
    JP Z,TypeMismatchError
    OR A                            ; negative for an integer, odd parity for a single
    LD C,[HL]                       ; push the low word
    INC HL
    LD B,[HL]
    PUSH BC
    JP M,PushType                   ; an integer is all pushed
    INC HL                          ; push the high word
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    JP PO,PushType                  ; a single is all pushed
    LD HL,AccumulatorDoubleLow      ; a double's low four bytes too
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    ;; Also: VPUSHD (GWBAS)
    PushType:
    ADD A,$03                       ; A = the type
    LD C,E                          ; C = the operator
    LD B,A                          ; B = the left operand's type
    PUSH BC
    LD BC,ApplyOperator             ; apply it at ApplyOperator
.endproc

;; Pushes the routine that will apply the operator, then evaluates the right operand from the operator.
;;
;; Continues at <EvaluateExpression::NextOperand>.
;;
;; In:    BC = the routine, D = the operator's precedence, Work3 = the text at the operator
;; Also: FINTMP (GWBAS)
.proc EvaluateRightOperand
    PUSH BC
    LD HL,[Work3]
    JP EvaluateExpression::NextOperand
.endproc

;; Gathers the relational operators after an operand into a mask in D: 1 for >, 2 for =, 4 for <.
;;
;; Continues at <FinishRelation> with D = the mask.
;;
;; In:    A = the first relational token, HL = the text there
;; Errors: SN for the same relation twice
;; Entry: NextRelation = takes the next token, with D the mask so far
;; Also: DORELS (GWBAS)
.proc ReadRelations
    LD D,$00
    ;; Also: LOPREL (GWBAS)
    NextRelation:
    SUB TOKEN_GREATER               ; > = < become 0 1 2
    JP C,FinishRelation
    CP $03
    JP NC,FinishRelation
    CP $01                          ; and 1 2 4
    RLA
    XOR D                           ; add the bit, a smaller result if it was there
    CP D
    LD D,A
    JP C,SyntaxError
    LD [Work3],HL                   ; the operator's position
    CALL GetNextCharacter
    JP NextRelation
.endproc

;; Pushes the left operand of ^ in single precision, then evaluates the right one.
;;
;; Continues at <EvaluateRightOperand>, to apply <RaiseToPower>.
;;
;; In:    AccumulatorLow = the left operand
;; Also: EXPSTK (GWBAS)
.proc PushPowerOperand
    CALL CsngFunction               ; ^ works in single precision
    CALL PushSingle                 ; push it
    LD BC,RaiseToPower              ; forces the right one too, and raises
    LD D,$7F                        ; ^'s precedence
    JP EvaluateRightOperand
.endproc

;; Pushes the left operand of AND, OR, XOR, EQV, IMP, MOD or \ as an integer, then evaluates the right one.
;;
;; Continues at <EvaluateRightOperand>, to apply <ApplyIntegerLogic>.
;;
;; In:    D = the operator's precedence, which tells <ApplyIntegerLogic> the operator
;; Also: ANDORD (GWBAS)
.proc PushIntegerOperand
    PUSH DE
    CALL CintFunction               ; HL = the integer
    POP DE
    PUSH HL
    LD BC,ApplyIntegerLogic
    JP EvaluateRightOperand
.endproc

;; Pushes the left operand of a relation and evaluates the right one, comparing them at <ApplyRelation>.
;;
;; Numbers go through <ApplyOperator> as operator 4, the comparison; strings push their descriptor for
;; <CompareStrings>. If the pending operator binds at least as tightly, it returns at once, the relation unapplied.
;;
;; In:    D = the relations' mask, B = the pending precedence
;; Also: FINREL (GWBAS)
.proc FinishRelation
    LD A,B                          ; relations have precedence 100
    CP $64
    RET NC
    PUSH BC                         ; keep the pending precedence
    PUSH DE                         ; and the mask, for ApplyRelation
    LD DE,$6404                     ; D = precedence 100, E = operator 4, compare
    LD HL,ApplyRelation             ; the result becomes true or false there
    PUSH HL
    CALL TestValueType
    JP NZ,PushNumber                ; a number
    LD HL,[AccumulatorLow]          ; a string: its descriptor
    PUSH HL
    LD BC,CompareStrings
    JP EvaluateRightOperand
.endproc

;; Applies an arithmetic operator or a numeric comparison to the left operand on the stack and the FAC.
;;
;; Both are brought to the wider of their types first. Integer routines get the left operand in DE and the
;; right in HL; single ones the left in BC/DE and the right in the FAC; double ones the left in the FAC and
;; the right in <Argument>.
;;
;; The stack holds the left operand's type (B) and the operator (C) as a word, then the left operand.
;; Errors: TM for a string on the right
;; Also: APPLOP (GWBAS)
.proc ApplyOperator
    POP BC                          ; B = the left type, C = the operator
    LD A,C
    LD [TokenizeState],A            ; the operator, kept for the dispatch
    LD A,[ValueType]
    CP B                            ; the same types?
    JP NZ,MatchTypes
    CP $02
    JP Z,ApplyIntegerOperator
    CP $04
    JP Z,ApplySingleOperator::BothSingle
    JP NC,ApplyDoubleOperator::BothDouble
.endproc

;; Converts the operand of the narrower type, for <ApplyOperator>'s operands of two types.
;;
;; In:    A = the FAC's type, B = the left operand's type
;; Errors: TM for a string in the FAC
;; Also: VALNSM (GWBAS)
.proc MatchTypes
    LD D,A                          ; D = the FAC's type
    LD A,B
    CP $08                          ; the left one double
    JP Z,ApplyDoubleOperator
    LD A,D
    CP $08                          ; the right one double
    JP Z,ConvertLeftToDouble
    LD A,B
    CP $04                          ; the left one single
    JP Z,ApplySingleOperator
    LD A,D
    CP $03                          ; a string on the right
    JP Z,TypeMismatchError
    JP NC,ConvertLeftToSingle       ; the right one single
.endproc

;; Applies an integer operator through <IntegerOperators>, with the left operand in DE and the right in HL.
;;
;; In:    C = the operator, the left operand on the stack
;; Also: INTDPC (GWBAS)
.proc ApplyIntegerOperator
    LD HL,IntegerOperators
    LD B,$00
    ADD HL,BC                       ; two bytes an entry
    ADD HL,BC
    LD C,[HL]                       ; BC = the routine
    INC HL
    LD B,[HL]
    POP DE                          ; DE = the left operand
    LD HL,[AccumulatorLow]          ; HL = the right operand
    PUSH BC                         ; run the routine
    RET
.endproc

;; Applies a double precision operator whose left operand is double, converting the FAC to double.
;;
;; The left operand is on the stack.
;; Entry: BothDouble = the FAC already double, PopSingle = pops a single into the FAC,
;;   ConvertLeft = makes the FAC double and dispatches, Dispatch = dispatches through the table in HL
;; Also: STKDBL (GWBAS)
.proc ApplyDoubleOperator
    CALL CdblFunction
    ;; Also: DBLDPC (GWBAS)
    BothDouble:
    CALL StoreInArg                 ; the right operand to Argument
    POP HL                          ; the left one's low half into the FAC
    LD [AccumulatorMiddle],HL
    POP HL
    LD [AccumulatorDoubleLow],HL
    ;; Also: SNGDBL (GWBAS)
    PopSingle:
    POP BC                          ; and its high half
    POP DE
    CALL LoadSingleFromBcde
    ;; Also: SETDBL (GWBAS)
    ConvertLeft:
    CALL CdblFunction               ; the left operand double
    LD HL,DoubleOperators
    ;; Also: DODSP (GWBAS)
    Dispatch:
    LD A,[TokenizeState]            ; the operator's entry,
    RLCA                            ; two bytes each
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    LD A,[HL]                       ; HL = the routine
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
.endproc

;; Applies an operator to a double FAC and an integer or single left operand, which becomes double.
;;
;; In:    B = the left operand's type, the left operand on the stack
;; Also: FACDBL (GWBAS)
.proc ConvertLeftToDouble
    LD A,B
    PUSH AF
    CALL StoreInArg                 ; the right operand to Argument
    POP AF
    LD [ValueType],A                ; the FAC takes the left one's type
    CP $04
    JP Z,ApplyDoubleOperator::PopSingle ; a single
    POP HL                          ; an integer
    LD [AccumulatorLow],HL
    JP ApplyDoubleOperator::ConvertLeft
.endproc

;; Applies an operator whose left operand is single, converting the FAC to single.
;;
;; The left operand is on the stack.
;; Entry: BothSingle = the FAC already single, Dispatch = dispatches, with BC/DE the left operand
;; Also: STKSNG (GWBAS)
.proc ApplySingleOperator
    CALL CsngFunction
    ;; Also: SNGDPC (GWBAS)
    BothSingle:
    POP BC                          ; BC/DE = the left operand
    POP DE
    ;; Also: SNGDO (GWBAS)
    Dispatch:
    LD HL,SingleOperators
    JP ApplyDoubleOperator::Dispatch
.endproc

;; Applies an operator to a single FAC and an integer left operand, which becomes single.
;;
;; The left operand is on the stack.
;; Also: FACSNG (GWBAS)
.proc ConvertLeftToSingle
    POP HL                          ; HL = the left integer
    CALL PushSingle                 ; push the right operand
    CALL IntegerToSingle::FromHl    ; the left one single,
    CALL CopySingleToBcde           ; into BC/DE
    POP HL                          ; the right one back into the FAC
    LD [AccumulatorHigh],HL
    POP HL
    LD [AccumulatorLow],HL
    JP ApplySingleOperator::Dispatch
.endproc

;; Divides two integers with /, in single precision, so that 1/3 is .333333 and not 0.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   AccumulatorLow = the quotient, a single
;; Also: INTDIV (GWBAS)
.proc DivideIntegers
    PUSH HL
    EX DE,HL
    CALL IntegerToSingle::FromHl    ; the dividend single,
    POP HL
    CALL PushSingle                 ; pushed
    CALL IntegerToSingle::FromHl    ; the divisor single
    JP DivideByTen::DividePushed
.endproc

;; Evaluates one operand at HL into the FAC.
;;
;; In:    HL = the text before the operand
;; Out:   HL = the text after the operand, AccumulatorLow = the value, ValueType = its type
;; Errors: MO if there is no operand
;; Also: EVAL (GWBAS)
.proc EvaluateOperand
    CALL GetNextCharacter
    JP Z,MissingOperandError        ; nothing there
    JP C,ParseNumber                ; a digit starts a number
    CALL IsLetter                   ; a letter starts a variable
    JP NC,LoadVariable
    CP $20                          ; a crunched constant
    JP C,LoadSavedConstant
    INC A                           ; $FF starts a function
    JP Z,CallFunction
    DEC A
    CP TOKEN_PLUS                   ; + is ignored
    JP Z,EvaluateOperand
    CP TOKEN_MINUS                  ; -
    JP Z,ApplyMinus
    CP '"'                          ; a string
    JP Z,ScanString::AfterCharacter
    CP TOKEN_NOT                    ; NOT
    JP Z,ApplyNot
    CP '&'                          ; &H or &O
    JP Z,ReadRadixConstant
    CP TOKEN_ERR                    ; ERR
    JP NZ,EvaluateErl
    CALL GetNextCharacter
    LD A,[LastError]                ; the last error's code
    PUSH HL
    CALL ReturnByte                 ; as an integer
    POP HL
    RET
.endproc

;; Evaluates ERL, the line of the last error, or tries the next kind of operand.
;;
;; In:    A = the token, HL = the text at it
;; Out:   HL = the text after the operand, AccumulatorLow = the value
;; Also: NTERC (GWBAS)
.proc EvaluateErl
    CP TOKEN_ERL                    ; ERL
    JP NZ,EvaluateVarptr
    CALL GetNextCharacter
    PUSH HL
    LD HL,[ErrorLine]
    CALL UnsignedToSingle           ; unsigned, as a single
    POP HL
    RET
.endproc

;; Evaluates VARPTR: the address of a variable, or of a file's data buffer for VARPTR(#n).
;;
;; In:    A = the token, HL = the text at it
;; Out:   HL = the text after the operand, AccumulatorLow = the address, an integer
;; Errors: FC for a variable that does not exist yet, Bad file number
;; Also: NTERL (GWBAS)
.proc EvaluateVarptr
    CP TOKEN_VARPTR                 ; VARPTR
    JP NZ,EvaluateTokenOperand
    CALL GetNextCharacter
    CALL CheckCharacter
    .byte '('
    CP '#'                          ; a file?
    JP NZ,FindVarptrVariable
    CALL SkipAndEvaluateByte        ; the file's number
    PUSH HL
    CALL FindFileBuffer             ; DE = its buffer
    POP HL
    JP FindVarptrVariable::ReturnAddress
.endproc

;; Finds VARPTR's variable, without creating it.
;;
;; Continues at <FindVarptrVariable::ReturnAddress> with DE = its address, or 0.
;;
;; In:    HL = the text at the variable
;; Entry: ReturnAddress = returns the address in DE
;; Also: NVRFIL (GWBAS)
.proc FindVarptrVariable
    CALL FindExistingVariable
    ;; Also: VARRET (GWBAS)
    ReturnAddress:
    CALL CheckCharacter
    .byte ')'
    PUSH HL
    EX DE,HL
    LD A,H                          ; zero: it does not exist
    OR L
    JP Z,IllegalFunctionCall
    CALL SingleToInteger::StoreInteger ; the address as an integer
    POP HL
    RET
.endproc

;; Dispatches the operands that start with a token: USR, INSTR, `INKEY$`, `STRING$`, `INPUT$` and FN.
;;
;; Anything else must be an expression in parentheses.
;;
;; In:    A = the token or character, HL = the text at it
;; Out:   HL = the text after the operand, AccumulatorLow = the value
;; Also: NTVARP (GWBAS)
.proc EvaluateTokenOperand
    CP TOKEN_USR                    ; USR
    JP Z,CallUserRoutine
    CP TOKEN_INSTR                  ; INSTR
    JP Z,InstrFunction
    CP TOKEN_INKEY                  ; INKEY$
    JP Z,InkeyFunction
    CP TOKEN_STRING                 ; STRING$
    JP Z,StringFunction
    CP TOKEN_INPUT                  ; INPUT$, which has INPUT's token
    JP Z,InputStringFunction
    CP TOKEN_FN                     ; FN
    JP Z,CallUserFunction
.endproc

;; Evaluates an expression in parentheses.
;;
;; In:    HL = the text at the opening parenthesis
;; Out:   HL = the text after the closing one, AccumulatorLow = the value, ValueType = its type
;; Errors: SN without either parenthesis
;; Also: PARCHK (GWBAS)
.proc EvaluateParenthesized
    CALL EvaluateAfterParenthesis
    CALL CheckCharacter
    .byte ')'
    RET
.endproc

;; Evaluates unary minus: the operand, at a precedence above everything but ^, then negates it.
;;
;; In:    HL = the text at the minus
;; Out:   HL = the text after the operand, AccumulatorLow = the value
;; Entry: RestoreText = pops HL and returns, where the functions return
;; Also: DOMIN (GWBAS)
.proc ApplyMinus
    LD D,$7D                        ; below ^, above the rest
    CALL EvaluateExpression::NextOperand
    LD HL,[Work2]
    PUSH HL
    CALL NegateNumber               ; negate it
    ;; Also: LABBCK (GWBAS)
    RestoreText:
    POP HL
    RET
.endproc

;; Evaluates a variable: a number's value into the FAC, a string's descriptor address into <AccumulatorLow>.
;;
;; In:    HL = the text at the name
;; Out:   HL = the text after the name, AccumulatorLow = the value or descriptor
;; Entry: AfterSearch = <FindVariable>'s return address here, which <CreateVariable> (Variables.asm) tests to give a
;;   missing variable's zero or empty string rather than create it
;; Also: ISVAR (GWBAS)
.proc LoadVariable
    CALL FindVariable               ; DE = the variable
    ;; Also: RETVAR (GWBAS)
    AfterSearch:
    PUSH HL
    EX DE,HL
    LD [AccumulatorLow],HL          ; a string's descriptor
    CALL TestValueType
    CALL NZ,LoadNumber              ; a number's value
    POP HL
    RET
.endproc

;; Turns a lowercase letter into a capital.
;;
;; In:    HL = the address of the character
;; Out:   A = the character, in capitals
;; Keeps: BC, DE, HL
;; Entry: Convert = takes the character in A, not at HL
;; Also: MAKUPL (GWBAS)
.proc ReadUppercase
    LD A,[HL]
    ;; Also: MAKUPS (GWBAS)
    Convert:
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    AND $5F
    RET
.endproc

;; Reads a line number, or an &H or &O constant.
;;
;; <Initialize> reads the numbers of the command line's /F:, /M: and /S: switches through it, so they may be &H or &O
;; constants (Init.asm). Line numbers in programs are read by <ReadLineNumber> itself.
;;
;; In:    A = the first character, HL = the text at it
;; Out:   DE = the number, HL = the text after it
;; Also: CNSGET (GWBAS)
.proc ReadSwitchNumber
    CP '&'
    JP NZ,ReadLineNumber
.endproc

;; Reads an &H hexadecimal or &O (or plain &) octal constant into the FAC as an integer.
;;
;; In:    HL = the text at the &
;; Out:   HL = the text after the constant, DE = the value, AccumulatorLow = the value
;; Errors: OV for more than 4 hex digits or an octal value past 65535, SN for an 8 or 9 in an octal one
;; Also: OCTCNS (GWBAS)
.proc ReadRadixConstant
    LD DE,$0000                     ; DE = the value
    CALL GetNextCharacter
    CALL ReadUppercase::Convert
    CP 'O'
    JP Z,ReadOctalDigits::NextDigit
    CP 'H'
    JP NZ,ReadOctalDigits           ; & alone is octal
    LD B,$05                        ; at most 4 digits
.endproc

;; Reads the digits of an &H constant.
;;
;; Continues at <FinishRadixConstant>.
;;
;; In:    HL = the text before the digit, DE = the value so far, B = the digits allowed, plus one
;; Errors: OV for a fifth digit
;; Also: LOPHEX (GWBAS)
.proc ReadHexDigit
    INC HL
    LD A,[HL]
    CALL ReadUppercase::Convert
    CALL IsLetter                   ; a letter?
    EX DE,HL                        ; HL = the value
    JP NC,ReadHexLetter
    CP '9'+1                        ; not a digit: the end
    JP NC,FinishRadixConstant
    SUB '0'
    JP C,FinishRadixConstant
    JP AddHexDigit
.endproc

;; Takes a letter of an &H constant, A to F, or ends the constant at another.
;;
;; In:    A = the letter, HL = the value
;; Also: ALPTST (GWBAS)
.proc ReadHexLetter
    CP 'F'+1
    JP NC,FinishRadixConstant
    SUB 'A'-10
.endproc

;; Adds a hex digit to the value.
;;
;; In:    A = the digit, HL = the value
;; Also: NXTHEX (GWBAS)
.proc AddHexDigit
    ADD HL,HL                       ; four bits up
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    OR L
    LD L,A
    EX DE,HL
    DEC B
    JP NZ,ReadHexDigit
    JP OverflowError
.endproc

;; Reads the digits of an &O constant.
;;
;; Continues at <FinishRadixConstant>.
;;
;; In:    HL = the text at the digit, for <ReadOctalDigits>, or before it, DE = the value so far
;; Errors: OV past 65535, SN for an 8 or a 9
;; Entry: NextDigit = HL before the digit
;; Also: LOPOC2 (GWBAS)
.proc ReadOctalDigits
    DEC HL
    ;; Also: LOPOCT (GWBAS)
    NextDigit:
    CALL GetNextCharacter
    EX DE,HL                        ; HL = the value
    JP NC,FinishRadixConstant       ; not a digit: the end
    CP '8'
    JP NC,SyntaxError
    LD BC,OverflowError             ; a bit out of the top overflows
    PUSH BC
    ADD HL,HL                       ; three bits up
    RET C
    ADD HL,HL
    RET C
    ADD HL,HL
    RET C
    POP BC
    LD B,$00
    SUB '0'
    LD C,A
    ADD HL,BC
    EX DE,HL
    JP NextDigit
.endproc

;; Ends an &H or &O constant: the value becomes the FAC's integer.
;;
;; In:    HL = the value, DE = the text
;; Out:   HL = the text, DE = the value, AccumulatorLow = the value
;; Also: HOCFIN (GWBAS)
.proc FinishRadixConstant
    CALL SingleToInteger::StoreInteger
    EX DE,HL
    RET
.endproc

;; Calls a built-in function through <FunctionTable>, first evaluating its arguments.
;;
;; `LEFT$`, `RIGHT$` and `MID$` get the string's descriptor and the byte argument on the stack, and the text pointer
;; in DE, and read the rest themselves. The others get their one argument in the FAC, in single precision for the
;; functions from SQR to ATN, and return through <ApplyMinus::RestoreText>. RND without an argument goes to
;; <RandomWithoutArgument>.
;;
;; In:    HL = the text at the $FF before the function's token
;; Out:   HL = the text after the function, AccumulatorLow = the value
;; Also: ISFUN (GWBAS)
.proc CallFunction
    INC HL
    LD A,[HL]                       ; the function's token
    SUB FUNCTION_LEFT               ; A = its number from 0
    CP FUNCTION_RND-FUNCTION_LEFT   ; RND?
    JP NZ,CallNumberedFunction
    PUSH HL
    CALL GetNextCharacter
    CP '('                          ; RND without an argument
    POP HL
    JP NZ,RandomWithoutArgument
    LD A,$07
.endproc

;; Calls the function numbered A.
;;
;; In:    A = the function's number, HL = the text at its token
;; Out:   HL = the text after the function, AccumulatorLow = the value
;; Also: NTMRND (GWBAS)
.proc CallNumberedFunction
    LD B,$00
    RLCA                            ; BC = its offset in FunctionTable
    LD C,A
    PUSH BC
    CALL GetNextCharacter
    LD A,C
    CP $05                          ; LEFT$, RIGHT$ or MID$?
    JP NC,CallWithOneArgument
    CALL EvaluateAfterParenthesis   ; the string
    CALL CheckCharacter
    .byte ','
    CALL CheckString
    EX DE,HL
    LD HL,[AccumulatorLow]          ; its descriptor
    EX [SP],HL                      ; under the offset
    PUSH HL
    EX DE,HL
    CALL EvaluateByte               ; E = the number
    EX DE,HL                        ; DE = the text, HL = the number
    EX [SP],HL                      ; stack the number, HL = the offset
    JP DispatchFunction::ThroughTable
.endproc

;; Evaluates a function's argument in parentheses, in single precision where needed, and calls it.
;;
;; In:    HL = the text at the parenthesis, the function's offset on the stack
;; Out:   HL = the text after the function, AccumulatorLow = the value
;; Also: OKNORM (GWBAS)
.proc CallWithOneArgument
    CALL EvaluateParenthesized
    EX [SP],HL                      ; stack the text, HL = the offset
    LD A,L
    CP $0C                          ; SGN, INT and ABS take any type
    JP C,DispatchFunction
    CP $1B                          ; SQR to ATN take singles
    PUSH HL
    CALL C,CsngFunction
    POP HL
.endproc

;; Calls the function at offset HL in <FunctionTable>, returning through <ApplyMinus::RestoreText>.
;;
;; In:    HL = the offset, the text pointer on the stack
;; Entry: ThroughTable = calls it without returning through <ApplyMinus::RestoreText>
;; Also: NOTFRF (GWBAS)
.proc DispatchFunction
    LD DE,ApplyMinus::RestoreText   ; restore the text pointer after
    PUSH DE
    LD A,$01                        ; one overflow message at most
    LD [OverflowPrint],A
    ;; Also: FINGO (GWBAS)
    ThroughTable:
    LD BC,FunctionTable
.endproc

;; Jumps to the address in the table at BC, entry HL.
;;
;; In:    BC = the table, HL = the entry's offset
;; Also: DISPAT (GWBAS)
.proc JumpThroughTable
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    JP [HL]
.endproc

;; Reads the sign of a number's exponent, for <ParseNumber>.
;;
;; In:    A = the character after the E, D = the exponent's sign flag, HL = the text
;; Out:   D = one less for a minus, zero = set for a sign, else HL = the text before the character
;; Also: MINPLS (GWBAS)
.proc ReadExponentSign
    DEC D                           ; assume minus
    CP TOKEN_MINUS                  ; the - token
    RET Z
    CP '-'
    RET Z
    INC D                           ; plus
    CP '+'
    RET Z
    CP TOKEN_PLUS                   ; the + token
    RET Z
    DEC HL                          ; no sign: read the digit again
    RET
.endproc

;; Turns a comparison's result into -1 for true or 0 for false, by the relations written.
;;
;; Continues at <ApplyNextOperator> with <AccumulatorLow> = the integer result.
;;
;; In:    A = the comparison: 1 for less, 0 for equal, -1 for greater, the mask from <ReadRelations> on the stack
;; Also: DOCMP (GWBAS)
.proc ApplyRelation
    INC A                           ; 1 2 4 for > = <
    ADC A,A
    POP BC                          ; B = the mask
    AND B                           ; any match?
    ADD A,$FF                       ; carry if so
    SBC A,A                         ; -1 or 0
    CALL ByteToInteger              ; as an integer
    JP ResumeOperators
.endproc

;; Evaluates NOT: its operand, at a precedence just below the relations, complemented as an integer.
;;
;; Continues at <ApplyNextOperator> with <AccumulatorLow> = the result.
;;
;; In:    HL = the text at the NOT
;; Also: NOTER (GWBAS)
.proc ApplyNot
    LD D,$5A                        ; precedence 90: NOT A=B is NOT (A=B)
    CALL EvaluateExpression::NextOperand
    CALL CintFunction
    LD A,L
    CPL
    LD L,A
    LD A,H
    CPL
    LD H,A
    LD [AccumulatorLow],HL
    POP BC                          ; drop EvaluateOperand's return: the text pointer is in Work2
.endproc

;; Goes back to <ApplyNextOperator>, to apply the operator after the operand.
;; Also: RETAPG (GWBAS)
.proc ResumeOperators
    JP ApplyNextOperator
.endproc

;; Sets the flags for the FAC's type.
;;
;; Out:   A = the type less 3, carry = clear for a double, zero = set for a string,
;;   negative = set for an integer
;; Keeps: BC, DE, HL
;; Also: GETYPR (GWBAS)
.proc TestValueType
    LD A,[ValueType]
    CP $08
    JP NC,TestDouble
    SUB $03                         ; -1 0 1
    OR A
    SCF                             ; carry: not a double
    RET
.endproc

;; Sets the flags for a double: carry, zero and negative clear.
;; Also: NCASE (L2BAS)
.proc TestDouble
    SUB $03
    OR A
    RET
.endproc

;; Applies AND, OR, XOR, EQV, IMP, MOD or \ to the integer on the stack and the FAC.
;;
;; The operator's precedence in B tells which: 40 IMP, 50 EQV, 60 XOR, 70 OR, 80 AND, 122 MOD, 123 \.
;;
;; In:    B = the precedence, the left operand on the stack
;; Out:   AccumulatorLow = the integer result
;; Also: DANDOR (GWBAS)
.proc ApplyIntegerLogic
    LD A,B
    PUSH AF
    CALL CintFunction               ; HL = the right operand
    POP AF
    POP DE                          ; DE = the left one
    CP $7A                          ; MOD
    JP Z,ModuloIntegers
    CP $7B                          ; \
    JP Z,DivideToInteger
    LD BC,ReturnByte::ReturnWord    ; A and L become the result
    PUSH BC
    CP $46                          ; OR?
    JP NZ,ApplyAnd
    LD A,E
    OR L
    LD L,A
    LD A,H
    OR D
    RET
.endproc

;; Applies AND, or tries the next operator, for <ApplyIntegerLogic>.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
;; Also: NOTOR (GWBAS)
.proc ApplyAnd
    CP $50                          ; AND?
    JP NZ,ApplyXor
    LD A,E
    AND L
    LD L,A
    LD A,H
    AND D
    RET
.endproc

;; Applies XOR, or tries the next operator, for <ApplyIntegerLogic>.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
;; Also: NOTAND (GWBAS)
.proc ApplyXor
    CP $3C                          ; XOR?
    JP NZ,ApplyEqv
    LD A,E
    XOR L
    LD L,A
    LD A,H
    XOR D
    RET
.endproc

;; Applies EQV, or IMP, for <ApplyIntegerLogic>.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
;; Also: NOTXOR (GWBAS)
.proc ApplyEqv
    CP $32                          ; EQV?
    JP NZ,ApplyImp
    LD A,E
    XOR L
    CPL
    LD L,A
    LD A,H
    XOR D
    CPL
    RET
.endproc

;; Applies IMP for <ApplyIntegerLogic>: left IMP right is NOT (left AND NOT right).
;;
;; In:    DE = the left operand, HL = the right one
;; Out:   A, L = the result
;; Also: NOTEQV (GWBAS)
.proc ApplyImp
    LD A,L
    CPL
    AND E
    CPL
    LD L,A
    LD A,H
    CPL
    AND D
    CPL
    RET
.endproc

;; Subtracts DE from HL and floats the result, unsigned, into the FAC.
;;
;; In:    HL, DE = the numbers
;; Out:   AccumulatorLow = HL - DE, a single
;; Also: GIVDBL (GWBAS)
.proc ReturnDifference
    LD A,L
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    JP UnsignedToSingle
.endproc

;; Returns LPOS: the printer's column, from 1.
;;
;; Out:   AccumulatorLow = the column, an integer
;; Also: LPOS (GWBAS)
.proc LposFunction
    LD A,[PrinterColumn]
    JP PosFunction::ReturnColumn
.endproc

;; Returns POS: the cursor's column, from 1.
;;
;; Out:   AccumulatorLow = the column, an integer
;; Entry: ReturnColumn = returns A plus one
;; Also: FN_POS (L2BAS), POS (GWBAS)
.proc PosFunction
    LD A,[CursorColumn]
    ReturnColumn:
    INC A
.endproc

;; Returns the byte in A as an integer in the FAC.
;;
;; In:    A = the byte
;; Out:   AccumulatorLow = the integer, ValueType = 2
;; Entry: ReturnWord = returns A and L as the high and low bytes
;; Also: SNGFLT (GWBAS)
.proc ReturnByte
    LD L,A
    XOR A
    ;; Also: GIVINT (GWBAS)
    ReturnWord:
    LD H,A
    JP SingleToInteger::StoreInteger
.endproc

;; Calls a USR function: its routine gets the argument in the FAC and returns through <PopHlAndReturn>.
;;
;; The routine is entered with A = the argument's type, HL = the address of the FAC, and DE = a string
;; argument's descriptor.
;;
;; In:    HL = the text at the USR token
;; Out:   HL = the text after the function, AccumulatorLow = the value the routine leaves
;; Also: USRFN (GWBAS)
.proc CallUserRoutine
    CALL FindUserRoutine            ; DE = the UserRoutines entry
    PUSH DE
    CALL EvaluateParenthesized      ; the argument
    EX [SP],HL                      ; keep the text, HL = the entry
    LD E,[HL]                       ; DE = the routine
    INC HL
    LD D,[HL]
    LD HL,PopHlAndReturn            ; return to restore the text pointer
    PUSH HL
    PUSH DE                         ; the routine, run by the RET
    LD A,[ValueType]
    PUSH AF
    CP $03                          ; a string's temporary is freed
    CALL Z,FreeAccumulatorString
    POP AF                          ; A = the type
    EX DE,HL                        ; DE = the descriptor
    LD HL,AccumulatorLow
    RET
.endproc

;; Reads the digit after USR or DEF USR and finds its entry in <UserRoutines>.
;;
;; In:    HL = the text at the USR token
;; Out:   DE = the entry, HL = the text after the digit
;; Entry: FromOffset = the entry at offset BC
;; Also: SCNUSR (GWBAS)
.proc FindUserRoutine
    CALL GetNextCharacter
    LD BC,$0000                     ; USR alone is USR0
    CP $1B                          ; a one-digit constant, $11 to $1A?
    JP NC,FromOffset
    CP $11
    JP C,FromOffset
    CALL GetNextCharacter
    LD A,[ConstantLow]              ; its value
    OR A
    RLA                             ; two bytes an entry
    LD C,A
    ;; Also: NOARGU (GWBAS)
    FromOffset:
    EX DE,HL
    LD HL,UserRoutines
    ADD HL,BC
    EX DE,HL
    RET
.endproc

;; Runs DEF USR: sets a USR function's address.
;;
;; In:    HL = the text at the USR token
;; Out:   HL = the end of the statement
;; Errors: SN without the equal sign
;; Also: DEFUSR (GWBAS)
.proc DefUsrStatement
    CALL FindUserRoutine            ; DE = the entry
    PUSH DE
    CALL CheckCharacter
    .byte TOKEN_EQUAL               ; the = token
    CALL EvaluateAddress            ; DE = the address
    EX [SP],HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    RET
.endproc

;; Runs DEF: DEF USR, or DEF FN, which stores the definition's text pointer as the function's value.
;;
;; The parameters are created as variables and the formula is skipped, as DATA skips a statement.
;;
;; In:    HL = the text after DEF, A = its first character
;; Out:   HL = the end of the statement
;; Errors: ID in direct mode, SN
;; Also: DEF (GWBAS)
.proc DefStatement
    CP TOKEN_USR                    ; DEF USR
    JP Z,DefUsrStatement
    CALL ReadFunctionName           ; DE = the function's value
    CALL RejectDirectMode
    EX DE,HL
    LD [HL],E                       ; the text after the name
    INC HL
    LD [HL],D
    EX DE,HL
    LD A,[HL]
    CP '('                          ; parameters?
    JP NZ,DataStatement
    CALL GetNextCharacter
.endproc

;; Creates the parameters of a DEF FN, then skips the rest of the statement.
;;
;; In:    HL = the text at a parameter
;; Also: SCNLIS (GWBAS)
.proc CreateParameters
    CALL FindVariable
    LD A,[HL]
    CP ')'
    JP Z,DataStatement
    CALL CheckCharacter
    .byte ','
    JP CreateParameters
.endproc

;; Calls a user function: binds the arguments to its parameters and evaluates its definition.
;;
;; Each argument is evaluated in the caller's context and converted to its parameter's type, then the parameters are
;; put in a new block (<NewParameters>), with the name of each. Once all are bound, the current block
;; (<ActiveParameters>) is pushed with its <PreviousParameters> link and <NewParameters> becomes <ActiveParameters>,
;; so <FindVariable> finds the parameters first.
;;
;; In:    HL = the text at the FN token
;; Out:   HL = the text after the call, AccumulatorLow = the value, of the function's type
;; Errors: UF for an undefined function, SN when the arguments and the parameters differ, FC when the
;;   parameter block would reach 100 bytes
;; Also: FNDOER (GWBAS)
.proc CallUserFunction
    CALL ReadFunctionName           ; DE = the function's value
    LD A,[ValueType]                ; its type, with carry clear
    OR A
    PUSH AF
    LD [Work2],HL                   ; the text after the name
    EX DE,HL
    LD A,[HL]                       ; HL = the definition's text
    INC HL
    LD H,[HL]
    LD L,A
    LD A,H                          ; zero: never defined
    OR L
    JP Z,UndefinedUserFunction
    LD A,[HL]
    CP '('                          ; parameters?
    JP NZ,EvaluateDefinition
    CALL GetNextCharacter
    LD [Work3],HL                   ; the parameter list
    EX DE,HL
    LD HL,[Work2]                   ; the arguments must follow
    CALL CheckCharacter
    .byte '('
    XOR A                           ; zero marks the last value to bind
    PUSH AF
    PUSH HL
    EX DE,HL
.endproc

;; Binds the next argument of an FN call: finds its parameter, evaluates the argument and keeps its value.
;;
;; In:    HL = the parameter list, the argument list on the stack
;; Also: ASGMOR (GWBAS)
.proc BindNextArgument
    LD A,$80                        ; no arrays
    LD [SubscriptMode],A
    CALL FindVariable               ; DE = the parameter
    EX DE,HL
    EX [SP],HL                      ; stack it, HL = the argument
    LD A,[ValueType]                ; the parameter's type
    PUSH AF
    PUSH DE
    CALL EvaluateExpression         ; the argument
    LD [Work2],HL
    POP HL
    LD [Work3],HL
    POP AF
    CALL ConvertToType              ; to the parameter's type
    LD C,$04
    CALL CheckStackRoom             ; room for 8 bytes
    LD HL,$FFF8                     ; -8: the value goes on the stack
    ADD HL,SP
    LD SP,HL
    CALL StoreNumberAtHl
    LD A,[ValueType]
    PUSH AF
    LD HL,[Work2]
    LD A,[HL]
    CP ')'                          ; the last argument
    JP Z,StoreParameters
    CALL CheckCharacter
    .byte ','
    PUSH HL
    LD HL,[Work3]
    CALL CheckCharacter             ; then another parameter too
    .byte ','
    JP BindNextArgument
.endproc

;; Notes the parameter just bound in <NewParameters>'s length, then binds the next value on the stack.
;;
;; The new length is on the stack.
;; Also: POPAS2 (GWBAS)
.proc KeepParameter
    POP AF
    LD [NewParameterLength],A
.endproc

;; Binds the values on the stack to their parameters in <NewParameters>, from the last, until the zero type.
;;
;; The stack holds each value's type, the value in 8 bytes, then its parameter.
;; Also: POPASG (GWBAS)
.proc StoreParameters
    POP AF                          ; the type
    OR A
    JP Z,FinishArguments            ; zero: all bound
    LD [ValueType],A
    LD HL,$0000
    ADD HL,SP
    CALL LoadNumber                 ; the value into the FAC
    LD HL,$0008
    ADD HL,SP
    LD SP,HL
    POP DE                          ; DE = the parameter
    LD L,$03                        ; L = the name's size
.endproc

;; Adds a parameter to <NewParameters>: copies its name, whose bytes it counts back from the value, then assigns the
;; value.
;;
;; In:    DE = the parameter's value, L = the size so far
;; Also: LPSIZL (GWBAS)
.proc StoreOneParameter
    INC L
    DEC DE
    LD A,[DE]
    OR A                            ; bit 7 set: still the name
    JP M,StoreOneParameter
    DEC DE                          ; back over the name's two characters, to the type
    DEC DE
    DEC DE
    LD A,[ValueType]
    ADD A,L                         ; B = the entry's size
    LD B,A
    LD A,[NewParameterLength]
    LD C,A                          ; C = NewParameters's length
    ADD A,B
    CP $64                          ; 100 bytes or more do not fit
    JP NC,IllegalFunctionCall
    PUSH AF                         ; the new length
    LD A,L
    LD B,$00
    LD HL,NewParameters
    ADD HL,BC                       ; HL = its end
    LD C,A
    CALL CopyForward::CheckCount    ; copy the name
    LD BC,KeepParameter
    PUSH BC
    PUSH BC
    JP AssignValue::WithoutConversion ; assign the value there
.endproc

;; Checks that the arguments and the parameters ended together, then evaluates the function.
;;
;; In:    Work2 = the argument list, Work3 = the parameter list
;; Also: FINASG (GWBAS)
.proc FinishArguments
    LD HL,[Work2]
    CALL GetNextCharacter           ; past the )
    PUSH HL
    LD HL,[Work3]
    CALL CheckCharacter
    .byte ')'
    .byte $3E                       ; LD A,$D5: skip the PUSH DE
.endproc

;; Makes <NewParameters> the active parameter block, evaluates the definition, and restores the caller's block.
;;
;; A string result in a parameter's space is copied to a temporary first, as the block will be overwritten.
;;
;; In:    HL = the definition's text, at the equal sign, the caller's text in DE, or already on the stack from
;;   <FinishArguments>
;; Errors: SN if the definition does not end after its formula
;; Also: FINVLS (GWBAS)
.proc EvaluateDefinition
    PUSH DE                         ; the caller's text
    LD [Work3],HL                   ; the definition's
    LD A,[ParameterLength]          ; ActiveParameters and its 4 bytes of header
    ADD A,$04
    PUSH AF
    RRCA
    LD C,A
    CALL CheckStackRoom             ; room on the stack
    POP AF
    LD C,A
    CPL                             ; HL = SP less the size
    INC A
    LD L,A
    LD H,$FF
    ADD HL,SP
    LD SP,HL
    PUSH HL
    LD DE,PreviousParameters        ; push PreviousParameters, ParameterLength and ActiveParameters
    CALL CopyForward::CheckCount
    POP HL
    LD [PreviousParameters],HL      ; link to them
    LD HL,[NewParameterLength]      ; NewParameters becomes ActiveParameters
    LD [ParameterLength],HL
    LD B,H
    LD C,L
    LD HL,ActiveParameters
    LD DE,NewParameters
    CALL CopyForward::CheckCount
    LD H,A                          ; NewParameters empty
    LD L,A
    LD [NewParameterLength],HL
    LD HL,[ActiveFunctions]         ; one more function active
    INC HL
    LD [ActiveFunctions],HL
    LD A,H
    OR L
    LD [NoFunctions],A
    LD HL,[Work3]
    CALL EvaluateAfterEqual         ; the definition
    DEC HL
    CALL GetNextCharacter           ; which must end there
    JP NZ,SyntaxError
    CALL TestValueType
    JP NZ,RestoreParameters         ; a number
    LD DE,NewDescriptor             ; a string in a temporary is safe
    LD HL,[AccumulatorLow]
    CALL CompareHlDe
    JP C,RestoreParameters
    CALL CopyString                 ; else copy it
    CALL MakeTemporary::FromDe
.endproc

;; Restores the caller's parameter block from the stack, then converts the result to the function's type.
;;
;; In:    PreviousParameters = the saved block, the caller's text and the function's type above it on the stack
;; Also: NOCPRS (GWBAS)
.proc RestoreParameters
    LD HL,[PreviousParameters]      ; the saved block
    LD D,H
    LD E,L
    INC HL
    INC HL
    LD C,[HL]                       ; BC = its length and header
    INC HL
    LD B,[HL]
    INC BC
    INC BC
    INC BC
    INC BC
    LD HL,PreviousParameters        ; back into PreviousParameters and on
    CALL CopyForward::CheckCount
    EX DE,HL                        ; drop it from the stack
    LD SP,HL
    LD HL,[ActiveFunctions]         ; one function less
    DEC HL
    LD [ActiveFunctions],HL
    LD A,H
    OR L
    LD [NoFunctions],A
    POP HL                          ; the caller's text
    POP AF                          ; the function's type
.endproc

;; Converts the FAC to the type in A through <TypeConversions>.
;;
;; In:    A = the type
;; Out:   AccumulatorLow = the value, of that type
;; Errors: TM for a string to a number or a number to a string, OV past the integer range
;; Keeps: HL
;; Also: DOCNVF (GWBAS)
.proc ConvertToType
    PUSH HL
    AND $07                         ; 8 becomes 0
    LD HL,TypeConversions
    LD C,A
    LD B,$00
    ADD HL,BC
    CALL JumpThroughTable
    POP HL
    RET
.endproc

;; Copies BC bytes from DE to HL, forward.
;;
;; In:    DE = the source, HL = the destination, BC = the count
;; Out:   DE, HL = past the bytes, BC = 0, A = 0
;; Entry: CheckCount = checks the count first
;; Also: BCTRAL (GWBAS)
.proc CopyForward
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    DEC BC
    ;; Also: BCTRAN (GWBAS)
    CheckCount:
    LD A,B
    OR C
    JP NZ,CopyForward
    RET
.endproc

;; Gives an ID error in direct mode.
;;
;; Keeps: BC, DE, HL
;; Errors: ID
;; Also: ERRDIR (GWBAS)
.proc RejectDirectMode
    PUSH HL
    LD HL,[CurrentLine]             ; direct mode is line 65535
    INC HL
    LD A,H
    OR L
    POP HL
    RET NZ
    LD E,ERROR_ILLEGAL_DIRECT       ; Illegal direct
    JP ReportError
.endproc

;; Requires FN, then finds the function's variable: its name with bit 7 set in the first letter.
;;
;; In:    HL = the text at the FN token
;; Out:   DE = the function's value, HL = the text after the name, ValueType = its type
;; Errors: SN without FN
;; Also: GETFNM (GWBAS)
.proc ReadFunctionName
    CALL CheckCharacter
    .byte TOKEN_FN                  ; the FN token
    LD A,$80                        ; no arrays
    LD [SubscriptMode],A
    OR [HL]                         ; C = the first letter, bit 7 set
    LD C,A
    JP FindVariable::HaveFirstCharacter
.endproc

;; Runs `MID$` on the left of an assignment, the one function allowed there.
;;
;; In:    A = the token less <TOKEN_END>, <TOKEN_FUNCTION> less <TOKEN_END> for a function, HL = the text at it
;; Errors: SN for anything but `MID$`
;; Also: ISMID (L2BAS)
.proc MidStatement
    CP TOKEN_FUNCTION-TOKEN_END     ; a function?
    JP NZ,SyntaxError
    INC HL
    LD A,[HL]
    INC HL
    CP FUNCTION_MID                 ; MID$
    JP Z,AssignMid
    JP SyntaxError
.endproc

;; Returns INP: the byte read from a port.
;;
;; In:    AccumulatorLow = the port
;; Out:   AccumulatorLow = the byte, an integer
;; Errors: FC for a port past 255
;; Also: FN_INP (L2BAS), FNINP (GWBAS)
.proc InpFunction
    CALL ConvertToByte
    LD [Port],A                     ; into the IN below
    ;; The port INP reads: the operand of the IN, set just above
    Port = * + 1
    IN A,[$00]
    JP ReturnByte
.endproc

;; Runs OUT: writes a byte to a port.
;;
;; In:    HL = the text after OUT
;; Out:   HL = the end of the statement
;; Errors: FC for a port or byte past 255
;; Also: ST_OUT (L2BAS), FNOUT (GWBAS)
.proc OutStatement
    CALL ReadPortAndByte            ; A = the byte, and sets the port below
    ;; OUT's port: the operand of its OUT, which <ReadPortAndByte> sets
    Port = * + 1
    OUT [$00],A
    RET
.endproc

;; Runs WAIT: waits until a port's byte, XORed with the third value and ANDed with the second, is not zero.
;;
;; In:    HL = the text after WAIT
;; Out:   HL = the end of the statement
;; Errors: FC for a value past 255
;; Also: FNWAIT (GWBAS)
.proc WaitStatement
    CALL ReadPortAndByte            ; A = the AND mask, and sets the port below
    PUSH AF
    LD E,$00                        ; the XOR mask is 0 if not given
    DEC HL
    CALL GetNextCharacter
    JP Z,WaitForPort
    CALL CheckCharacter
    .byte ','
    CALL EvaluateByte               ; E = the XOR mask
.endproc

;; Waits on WAIT's port with the masks.
;;
;; In:    E = the XOR mask, the AND mask on the stack
;; Entry: Poll = the loop, with D the AND mask
;; Also: NOTTHR (GWBAS)
.proc WaitForPort
    POP AF
    LD D,A                          ; D = the AND mask
    ;; Also: LOPINP (GWBAS)
    Poll:
    ;; WAIT's port: the operand of its IN, which <ReadPortAndByte> sets
    Port = * + 1
    IN A,[$00]
    XOR E
    AND D
    JP Z,Poll                       ; Ctrl+C cannot stop it
    RET
.endproc

;; Gives a syntax error, for the CONSOLE statement of other versions; nothing jumps here.
;; Also: CONSOL (GWBAS)
.proc ConsoleStatement
    JP SyntaxError
.endproc

;; Runs WIDTH: sets the console's or, for WIDTH LPRINT, the printer's line width.
;;
;; The last print zone's column is set too, for `PRINT`'s commas.
;;
;; In:    HL = the text after WIDTH, A = its first character
;; Out:   HL = the end of the statement
;; Errors: FC for a width past 255
;; Entry: SetTerminalWidth = sets the console's width
;; Also: WIDTHS (GWBAS)
.proc WidthStatement
    CP TOKEN_LPRINT                 ; LPRINT
    JP NZ,SetTerminalWidth
    CALL GetNextCharacter
    CALL EvaluateByte
    LD [PrinterWidth],A             ; the printer's width
    LD E,A
    CALL FindLastZone
    LD [PrinterZone],A              ; its last zone
    RET
    SetTerminalWidth:
    CALL EvaluateByte
    LD [TerminalWidth],A            ; the console's width
    LD E,A
    CALL FindLastZone
    LD [TerminalZone],A             ; its last zone
    RET
.endproc

;; Works out the column of the last 14-column print zone a line of a given width can start a comma's item in.
;;
;; In:    A, E = the width
;; Out:   A = the width less its remainder by 14, less 14
.proc FindLastZone
    SUB 14                          ; the remainder by 14, less 14
    JP NC,FindLastZone
    ADD A,28                        ; the remainder plus 14
    CPL                             ; negated
    INC A
    ADD A,E
    RET
.endproc

;; Evaluates the expression after the next character as an integer.
;;
;; In:    HL = the text, at the character before the expression's
;; Out:   DE = the integer, HL = the text after it, A = D, zero = set if it is 0-255,
;;   negative = set if it is negative
;; Errors: OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETINT (GWBAS)
.proc SkipAndEvaluateInteger
    CALL GetNextCharacter
.endproc

;; Evaluates the expression at HL as an integer.
;;
;; In:    HL = the text at the expression
;; Out:   DE = the integer, HL = the text after it, A = D, zero = set if it is 0-255,
;;   negative = set if it is negative
;; Errors: OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETIN2 (GWBAS)
.proc EvaluateInteger
    CALL EvaluateExpression
.endproc

;; Converts the value in the FAC to an integer in DE.
;;
;; In:    AccumulatorLow = the value, HL = the text
;; Out:   DE = the integer, A = D, zero = set if it is 0-255, negative = set if it is negative
;; Keeps: HL
;; Errors: OV past the integer range, TM for a string
;; Also: INTFR2 (GWBAS)
.proc ConvertToInteger
    PUSH HL
    CALL CintFunction               ; HL = the integer
    EX DE,HL
    POP HL
    LD A,D                          ; flags for the high byte
    OR A
    RET
.endproc

;; Reads OUT's or WAIT's port and first value, setting the port in both their instructions.
;;
;; In:    HL = the text at the port
;; Out:   A, E = the value, HL = the text after it
;; Errors: SN without the comma, FC for a value past 255
;; Also: SETIO (GWBAS)
.proc ReadPortAndByte
    CALL EvaluateByte               ; the port
    LD [WaitForPort::Port],A
    LD [OutStatement::Port],A
    CALL CheckCharacter
    .byte ','
    JP EvaluateByte
.endproc

;; Evaluates the expression after the next character as a byte.
;;
;; In:    HL = the text, at the character before the expression's
;; Out:   A, E = the byte, HL = the text after it, zero = set at the end of the statement
;; Errors: FC past 255 or negative, OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GTBYTC (GWBAS)
.proc SkipAndEvaluateByte
    CALL GetNextCharacter
.endproc

;; Evaluates the expression at HL as a byte.
;;
;; In:    HL = the text at the expression
;; Out:   A, E = the byte, HL = the text after it, zero = set at the end of the statement
;; Errors: FC past 255 or negative, OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETBYT (GWBAS)
.proc EvaluateByte
    CALL EvaluateExpression
.endproc

;; Converts the value in the FAC to a byte, and reads the character at HL again.
;;
;; In:    AccumulatorLow = the value, HL = the text
;; Out:   A, E = the byte, HL = the text, past any spaces, zero = set at the end of the statement
;; Errors: FC past 255 or negative, OV past the integer range, TM for a string
;; Also: CONINT (GWBAS)
.proc ConvertToByte
    CALL ConvertToInteger
    JP NZ,IllegalFunctionCall       ; past 255
    DEC HL                          ; flags for the character after it
    CALL GetNextCharacter
    LD A,E
    RET
.endproc
