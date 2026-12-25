; retrocore: style=strict

;; Evaluates an expression after an opening parenthesis, which it checks for.
;;
;; In: HL = the text
;; Out: as <EvaluateExpression>'s
.proc EvaluateAfterParenthesis
    RST $08                             ; CheckNextCharacter
    .byte '('
.endproc

;; Evaluates the expression at HL into the <Accumulator>.
;;
;; In: HL = the text, at the expression
;; Out: HL = the text after the expression, Accumulator = the value, ValueType = its type: 2 integer, 3 string
;;   (<Accumulator> = its descriptor), 4 single, 8 double
;; Errors: MO without an operand, SN, TM, OV and the errors of the functions called
;; Entry: AfterCharacter = HL at the character before the expression,
;;   NextOperand = evaluates only the operators that bind tighter than the precedence in D
;; Also: FRMEVL (GWBAS)
.proc EvaluateExpression
    DEC HL                              ; EvaluateOperand reads the character after HL

    ;; Also: FRMCHK (GWBAS)
    AfterCharacter:
    LD D,0                              ; any operator binds tighter than 0

    ;; Also: LPOPER (GWBAS)
    NextOperand:
    PUSH DE                             ; keep the pending operator's precedence
    LD C,1                              ; room for the recursion
    CALL CheckStackRoom
    CALL HookFormula
    CALL EvaluateOperand                ; the operand
.endproc

;; Goes on with an expression after an operand: keeps the text pointer, then applies the next operator.
;;
;; <JoinStrings> (Strings.asm) has <MakeTemporary> return here with the joined string, as an operand of its own.
;;
;; In: HL = the text after the operand
;; Also: TSTOP (GWBAS)
.proc ContinueExpression
    LD [Scratch2],HL
.endproc

;; Applies the operator after an operand, or returns at the end of the expression.
;;
;; An operator that binds no tighter than the pending one in B returns, so that the caller applies the
;; pending one first. Relations go to <ReadRelations>, and + of two strings to <JoinStrings>.
;;
;; In: Work2 = the text after the operand, the pending precedence on the stack
;; Out: HL = the text at the character that ended the expression, Work3 = the same
;; Also: RETAOP (GWBAS)
.proc ApplyNextOperator
    LD HL,[Scratch2]                    ; HL = the text after the operand
    POP BC                              ; B = the pending precedence
    LD A,[HL]
    LD [Scratch3],HL
    CP TOKEN_GREATER                    ; below >: not an operator
    RET C
    CP TOKEN_PLUS                       ; > = <: a relation, below +
    JR C,ReadRelations
    SUB TOKEN_PLUS                      ; E = the operator, 0 for +
    LD E,A
    JR NZ,DeferOperator
    LD A,[ValueType]                    ; + of a string joins strings
    CP 3
    LD A,E
    JP Z,JoinStrings
.endproc

;; Applies an arithmetic or logical operator, if it binds tighter than the pending one.
;;
;; Pushes the address of <ApplyNextOperator>, then the left operand as the operator needs it, and evaluates the right
;; one. An operator that does not bind tighter returns at once, unapplied.
;;
;; In: A, E = the operator, from 0 for + to 11 for \, B = the pending precedence, HL = the text at the operator
;; Also: NTPLUS (GWBAS)
.proc DeferOperator
    CP $0C                              ; past \: not an operator
    RET NC
    LD HL,OperatorPrecedence
    LD D,0
    ADD HL,DE
    LD A,B                              ; A = the pending precedence
    LD D,[HL]                           ; D = this operator's
    CP D                                ; binds no tighter: apply the pending one first
    RET NC
    PUSH BC                             ; keep the pending precedence
    LD BC,ApplyNextOperator             ; come back there after applying it
    PUSH BC
    LD A,D
    CALL HookFormulaOperator
    CP $51                              ; AND, OR, XOR, EQV and IMP in integers,
    JR C,PushIntegerOperand
    AND $FE                             ; and so do MOD (122) and \ (123)
    CP $7A
    JR Z,PushIntegerOperand
.endproc

;; Pushes the <Accumulator> as an operator's left operand, then evaluates the right one and applies them at <ApplyOperator>.
;;
;; The value is pushed in the <Accumulator>'s order, then the type and operator as one word.
;;
;; In: D = the operator's precedence, E = the operator
;; Errors: TM for a string
;; Entry: PushType = pushes the type and operator, with A the type less 3
;; Also: NUMREL (GWBAS)
.proc PushNumber
    LD HL,Accumulator+2
    LD A,[ValueType]
    SUB 3                               ; zero for a string,
    JP Z,TypeMismatchError
    OR A                                ; negative for an integer, odd parity for a single
    LD HL,[Accumulator+2]
    PUSH HL
    JP M,PushType                       ; an integer is all pushed
    LD HL,[Accumulator]
    PUSH HL
    JP PO,PushType                      ; a single is all pushed
    LD HL,[Accumulator+6]
    PUSH HL
    LD HL,[Accumulator+4]
    PUSH HL

    ;; Also: VPUSHD (GWBAS)
    PushType:
    ADD A,3                             ; A = the type
    LD C,E                              ; C = the operator
    LD B,A                              ; B = the left operand's type
    PUSH BC
    LD BC,ApplyOperator                 ; apply it at ApplyOperator
.endproc

;; Pushes the routine that will apply the operator, then evaluates the right operand from the operator.
;;
;; Continues at <EvaluateExpression::NextOperand>.
;;
;; In: BC = the routine, D = the operator's precedence, Work3 = the text at the operator
;; Also: FINTMP (GWBAS)
.proc EvaluateRightOperand
    PUSH BC
    LD HL,[Scratch3]
    JP EvaluateExpression::NextOperand
.endproc

;; Gathers the relational operators after an operand into a mask in D: 1 for >, 2 for =, 4 for <.
;;
;; Continues at <FinishRelation> with D = the mask.
;;
;; In: A = the first relational token, HL = the text there
;; Errors: SN for the same relation twice
;; Entry: NextRelation = takes the next token, with D the mask so far
;; Also: DORELS (GWBAS)
.proc ReadRelations
    LD D,0

    ;; Also: LOPREL (GWBAS)
    NextRelation:
    SUB TOKEN_GREATER                   ; > = < become 0 1 2
    JR C,FinishRelation
    CP 3
    JR NC,FinishRelation
    CP 1                                ; and 1 2 4
    RLA
    XOR D                               ; add the bit, a smaller result if it was there
    CP D
    LD D,A
    JP C,SyntaxError
    LD [Scratch3],HL                    ; the operator's position
    RST $10                             ; GetNextCharacter
    JR NextRelation
.endproc

;; Pushes the left operand of AND, OR, XOR, EQV, IMP, MOD or \ as an integer, then evaluates the right one.
;;
;; Continues at <EvaluateRightOperand>, to apply <ApplyIntegerLogic>.
;;
;; In: D = the operator's precedence, which tells <ApplyIntegerLogic> the operator
;; Also: ANDORD (GWBAS)
.proc PushIntegerOperand
    PUSH DE
    CALL CintFunction                   ; HL = the integer
    POP DE
    PUSH HL
    LD BC,ApplyIntegerLogic
    JR EvaluateRightOperand
.endproc

;; Pushes the left operand of a relation and evaluates the right one, comparing them at <ApplyRelation>.
;;
;; Numbers go through <ApplyOperator> as operator 4, the comparison; strings push their descriptor for
;; <CompareStrings>. If the pending operator binds at least as tightly, it returns at once, the relation unapplied.
;;
;; In: D = the relations' mask, B = the pending precedence
;; Also: FINREL (GWBAS)
.proc FinishRelation
    LD A,B                              ; relations have precedence 100
    CP 'd'
    RET NC
    PUSH BC                             ; keep the pending precedence
    PUSH DE                             ; and the mask, for ApplyRelation
    LD DE,$6405                         ; D = precedence 100, E = operator 4, compare
    LD HL,ApplyRelation                 ; the result becomes true or false there
    PUSH HL
    RST $28                             ; TestValueType
    JP NZ,PushNumber                    ; a number
    LD HL,[Accumulator+2]               ; a string: its descriptor
    PUSH HL
    LD BC,CompareStrings
    JR EvaluateRightOperand
.endproc

;; Applies an arithmetic operator or a numeric comparison to the left operand on the stack and the <Accumulator>.
;;
;; Both are brought to the wider of their types first. Integer routines get the left operand in DE and the
;; right in HL; single ones the left in BC/DE and the right in the FAC; double ones the left in the <Accumulator> and
;; the right in <Argument>.
;;
;; The stack holds the left operand's type (B) and the operator (C) as a word, then the left operand.
;; Errors: TM for a string on the right
;; Also: APPLOP (GWBAS)
.proc ApplyOperator
    POP BC                              ; B = the left type, C = the operator
    LD A,C
    LD [KeepText],A                     ; the operator, kept for the dispatch
    LD A,[ValueType]
    CP B                                ; the same types?
    JR NZ,MatchTypes
    CP 2
    JR Z,ApplyIntegerOperator
    CP 4
    JP Z,ApplySingleOperator::BothSingle
    JR NC,ApplyDoubleOperator::BothDouble
.endproc

;; Converts the operand of the narrower type, for <ApplyOperator>'s operands of two types.
;;
;; In: A = the <Accumulator>'s type, B = the left operand's type
;; Errors: TM for a string in the <Accumulator>
;; Also: VALNSM (GWBAS)
.proc MatchTypes
    LD D,A                              ; D = the Accumulator's type
    LD A,B
    CP 8                                ; the left one double
    JR Z,ApplyDoubleOperator
    LD A,D
    CP 8                                ; the right one double
    JR Z,ConvertLeftToDouble
    LD A,B
    CP 4                                ; the left one single
    JR Z,ApplySingleOperator
    LD A,D
    CP 3                                ; a string on the right
    JP Z,TypeMismatchError
    JR NC,ConvertLeftToSingle
.endproc

;; Applies an integer operator through <IntegerOperators>, with the left operand in DE and the right in HL.
;;
;; In: C = the operator, the left operand on the stack
;; Also: INTDPC (GWBAS)
.proc ApplyIntegerOperator
    LD HL,IntegerOperators
    LD B,0
    ADD HL,BC                           ; two bytes an entry
    ADD HL,BC
    LD C,[HL]                           ; BC = the routine
    INC HL
    LD B,[HL]
    POP DE                              ; DE = the left operand
    LD HL,[Accumulator+2]               ; HL = the right operand
    PUSH BC                             ; run the routine
    RET
.endproc

;; Applies a double precision operator whose left operand is double, converting the <Accumulator> to double.
;;
;; The left operand is on the stack.
;; Entry: BothDouble = the FAC already double, PopSingle = pops a single into the <Accumulator>,
;;   ConvertLeft = makes the <Accumulator> double and dispatches, Dispatch = dispatches through the table in HL
;; Also: STKDBL (GWBAS)
.proc ApplyDoubleOperator
    CALL CdblFunction

    ;; Also: DBLDPC (GWBAS)
    BothDouble:
    CALL StoreInArgument                ; the right operand to Argument
    POP HL                              ; the left one's low half into the Accumulator
    LD [Accumulator+4],HL
    POP HL
    LD [Accumulator+6],HL

    ;; Also: SNGDBL (GWBAS)
    PopSingle:
    POP BC                              ; and its high half
    POP DE
    CALL LoadSingleFromBcde

    ;; Also: SETDBL (GWBAS)
    ConvertLeft:
    CALL CdblFunction                   ; the left operand double
    LD HL,DoubleOperators

    ;; Also: DODSP (GWBAS)
    Dispatch:
    LD A,[KeepText]                     ; the operator's entry,
    RLCA                                ; two bytes each
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    LD A,[HL]                           ; HL = the routine
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
.endproc

;; Applies an operator to a double FAC and an integer or single left operand, which becomes double.
;;
;; In: B = the left operand's type, the left operand on the stack
;; Also: FACDBL (GWBAS)
.proc ConvertLeftToDouble
    LD A,B
    PUSH AF
    CALL StoreInArgument                ; the right operand to Argument
    POP AF
    LD [ValueType],A                    ; the Accumulator takes the left one's type
    CP 4
    JR Z,ApplyDoubleOperator::PopSingle
    POP HL                              ; an integer
    LD [Accumulator+2],HL
    JR ApplyDoubleOperator::ConvertLeft
.endproc

;; Applies an operator whose left operand is single, converting the <Accumulator> to single.
;;
;; The left operand is on the stack.
;; Entry: BothSingle = the <Accumulator> already single, Dispatch = dispatches, with BC/DE the left operand
;; Also: STKSNG (GWBAS)
.proc ApplySingleOperator
    CALL CsngFunction

    ;; Also: SNGDPC (GWBAS)
    BothSingle:
    POP BC                              ; BC/DE = the left operand
    POP DE

    ;; Also: SNGDO (GWBAS)
    Dispatch:
    LD HL,SingleOperators
    JR ApplyDoubleOperator::Dispatch
.endproc

;; Applies an operator to a single FAC and an integer left operand, which becomes single.
;;
;; The left operand is on the stack.
;; Also: FACSNG (GWBAS)
.proc ConvertLeftToSingle
    POP HL                              ; HL = the left integer
    CALL PushSingle                     ; push the right operand
    CALL IntegerToSingle::IntegerInHlToSingle ; the left one single,
    CALL CopySingleToBcde               ; into BC/DE
    POP HL                              ; the right one back into the Accumulator
    LD [Accumulator],HL
    POP HL
    LD [Accumulator+2],HL
    JR ApplySingleOperator::Dispatch
.endproc

;; Divides two integers in single precision, for the / operator.
;;
;; In: DE = the dividend, HL = the divisor
;; Out: Accumulator = the quotient, single precision
;; Errors: Division by zero
.proc DivideIntegers
    PUSH HL
    EX DE,HL
    CALL IntegerToSingle::IntegerInHlToSingle
    POP HL
    CALL PushSingle
    CALL IntegerToSingle::IntegerInHlToSingle
    JP DividePushedSingle::DividePushed
.endproc

;; Evaluates one operand at HL into the <Accumulator>.
;;
;; In: HL = the text before the operand
;; Out: HL = the text after the operand, Accumulator = the value, ValueType = its type
;; Errors: Missing operand if there is no operand
.proc EvaluateOperand
    RST $10                             ; GetNextCharacter
    JP Z,MissingOperandError            ; nothing there
    JP C,ParseNumber                    ; a digit starts a number
    CALL IsLetter                       ; a letter starts a variable
    JP NC,LoadVariable
    CP ' '                              ; a crunched constant
    JP C,LoadSavedConstant
    CALL HookFormulaOperand
    INC A                               ; a function
    JP Z,CallFunction
    DEC A
    CP TOKEN_PLUS                       ; a sign that changes nothing
    JR Z,EvaluateOperand
    CP TOKEN_MINUS
    JP Z,ApplyMinus
    CP '"'
    JP Z,ScanString::AfterCharacter
    CP TOKEN_NOT
    JP Z,ApplyNot
    CP '&'
    JP Z,ReadRadixConstant
    CP TOKEN_ERR
    JR NZ,EvaluateErl
    RST $10                             ; GetNextCharacter
    LD A,[ErrorNumber]                  ; the last error's code
    PUSH HL
    CALL ReturnByte                     ; as an integer
    POP HL
    RET
.endproc

.proc EvaluateErl
    CP TOKEN_ERL
    JR NZ,EvaluateVarptr
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD HL,[ErrorLine]
    CALL UnsignedToSingle               ; unsigned, as a single
    POP HL
    RET
.endproc

.proc EvaluateVarptr
    CP TOKEN_POINT
    JP Z,EvaluatePoint                  ; TIME$
    CP TOKEN_TIME
    JP Z,TimeFunction                   ; DATE$
    CP TOKEN_SPRITE
    JP Z,SpriteStringFunction           ; DAY$
    CP TOKEN_VDP
    JP Z,VdpFunction                    ; MAXFILES and MAXRAM
    CP TOKEN_BASE
    JP Z,BaseFunction                   ; HighMemory
    CP TOKEN_PLAY
    JP Z,PlayFunction
    CP TOKEN_DSKI
    JP Z,DskiFunction
    CP TOKEN_ATTR
    JP Z,AttributeFunction
    CP TOKEN_VARPTR
    JR NZ,EvaluateTokenOperand
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte '('
    CP '#'                              ; a file?
    JR NZ,FindVarptrVariable
    CALL SkipAndEvaluateByte            ; the file's number
    PUSH HL
    CALL FindFile                       ; its block
    EX DE,HL
    POP HL
    JR FindVarptrVariable::ReturnAddress
.endproc

;; Finds VARPTR's variable, without creating it.
;;
;; In: HL = the text at the variable
;; Entry: ReturnAddress = returns the address in DE as an integer
.proc FindVarptrVariable
    CALL FindExistingVariable           ; DE = the variable, 0 for a missing simple one
    ReturnAddress:
    RST $08                             ; CheckNextCharacter
    .byte ')'
    PUSH HL
    EX DE,HL
    LD A,H                              ; zero: it does not exist
    OR L
    JP Z,IllegalFunctionCall
    CALL CintFunction::StoreInteger     ; the address as an integer
    POP HL
    RET
.endproc

;; Evaluates INPUT$ (INPUT's token and a dollar sign) and the functions whose tokens follow the statements' ($C6-$CA),
;; then the rest through <FunctionTable>.
.proc EvaluateTokenOperand
    CP TOKEN_USR
    JP Z,CallUserRoutine
    CP TOKEN_INSTR
    JP Z,InstrFunction
    CP TOKEN_INKEY
    JP Z,InkeyFunction
    CP TOKEN_STRING
    JP Z,StringFunction
    CP TOKEN_INPUT                      ; INPUT$, which has INPUT's token
    JP Z,InputFunction
    CP TOKEN_CSRLIN
    JP Z,CsrlinFunction
    CP TOKEN_FN
    JP Z,CallUserFunction
.endproc

;; Evaluates an expression in parentheses.
;;
;; In: HL = the text at the opening parenthesis
;; Out: HL = the text after the closing one, Accumulator = the value, ValueType = its type
;; Errors: SN without either parenthesis
;; Also: PARCHK (GWBAS)
.proc EvaluateParenthesized
    CALL EvaluateAfterParenthesis
    RST $08                             ; CheckNextCharacter
    .byte ')'
    RET
.endproc

;; Evaluates unary minus: the operand, at a precedence above everything but ^, then negates it.
;;
;; In: HL = the text at the minus
;; Out: HL = the text after the operand, Accumulator = the value
;; Entry: RestoreText = pops HL and returns, where the functions return
;; Also: DOMIN (GWBAS)
.proc ApplyMinus
    LD D,$7D                            ; below ^, above the rest
    CALL EvaluateExpression::NextOperand
    LD HL,[Scratch2]
    PUSH HL
    CALL NegateNumber                   ; negate it

    ;; Also: LABBCK (GWBAS)
    RestoreText:
    POP HL
    RET
.endproc

;; Evaluates a variable: a number's value into the <Accumulator>, a string's descriptor address into <Accumulator>.
;;
;; In: HL = the text at the name
;; Out: HL = the text after the name, Accumulator = the value or descriptor
;; Entry: AfterSearch = <FindVariable>'s return address here, which <CreateVariable> (Variables.asm) tests to give a
;;   missing variable's zero or empty string rather than create it
;; Also: ISVAR (GWBAS)
.proc LoadVariable
    CALL FindVariable                   ; DE = the variable

    ;; Also: RETVAR (GWBAS)
    AfterSearch:
    PUSH HL
    EX DE,HL
    LD [Accumulator+2],HL               ; a string's descriptor
    RST $28                             ; TestValueType
    CALL NZ,LoadNumber                  ; a number's value
    POP HL
    RET
.endproc

;; Turns a lowercase letter into a capital.
;;
;; In: HL = the address of the character
;; Out: A = the character, in capitals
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
;; In: A = the first character, HL = the text at it
;; Out: DE = the number, HL = the text after it
;; Also: CNSGET (GWBAS)
.proc ReadSwitchNumber
    CP '&'
    JP NZ,ReadLineNumber
.endproc

;; Reads an &H hexadecimal or &O (or plain &) octal constant into the <Accumulator> as an integer.
;;
;; In: HL = the text at the &
;; Out: HL = the text after the constant, DE = the value, Accumulator = the value
;; Errors: OV for more than 4 hex digits or an octal value past 65535, SN for an 8 or 9 in an octal one
;; Also: OCTCNS (GWBAS)
.proc ReadRadixConstant
    LD DE,0                             ; DE = the value
    RST $10                             ; GetNextCharacter
    CALL ReadUppercase::Convert
    LD BC,$0102                         ; the bits of a digit, and the base
    CP 'B'
    JR Z,ReadHexDigit
    LD BC,$0308                         ; octal
    CP 'O'
    JR Z,ReadHexDigit
    LD BC,$0410                         ; hexadecimal
    CP 'H'
    JP NZ,SyntaxError                   ; a letter must follow the &
.endproc

;; Reads the digits of an &H constant.
;;
;; Continues at <FinishRadixConstant>.
;;
;; In: HL = the text before the digit, DE = the value so far, B = the digits allowed, plus one
;; Errors: OV for a fifth digit
;; Also: LOPHEX (GWBAS)
.proc ReadHexDigit
    INC HL
    LD A,[HL]
    EX DE,HL                            ; HL = the value

    ;; Also: LOPOCT (GWBAS)
    NextDigit:
    CALL ReadUppercase::Convert
    CP ':'
    JR C,AddDigit
    CP 'A'
    JR C,FinishRadixConstant
    SUB 7
    AddDigit:
    SUB '0'
    CP C
    JR NC,FinishRadixConstant
    PUSH BC
    Loop:
    ADD HL,HL                           ; three bits up
    JP C,OverflowError
    DJNZ Loop
    POP BC
    OR L
    LD L,A
    EX DE,HL
    JR ReadHexDigit
.endproc

;; Ends an &H or &O constant: the value becomes the <Accumulator>'s integer.
;;
;; In: HL = the value, DE = the text
;; Out: HL = the text, DE = the value, Accumulator = the value
;; Also: HOCFIN (GWBAS)
.proc FinishRadixConstant
    CALL CintFunction::StoreInteger
    EX DE,HL
    RET
.endproc

;; Calls a built-in function through <FunctionTable>, first evaluating its arguments.
;;
;; `LEFT$`, `RIGHT$` and `MID$` get the string's descriptor and the byte argument on the stack, and the text pointer
;; in DE, and read the rest themselves. The others get their one argument in the <Accumulator>, in single precision for the
;; functions from SQR to ATN, and return through <ApplyMinus::RestoreText>. RND without an argument goes to
;; <RandomWithoutArgument>.
;;
;; In: HL = the text at the $FF before the function's token
;; Out: HL = the text after the function, Accumulator = the value
;; Also: ISFUN (GWBAS)
.proc CallFunction
    INC HL
    LD A,[HL]                           ; the function's token
    SUB FUNCTION_LEFT                   ; A = its number from 0
.endproc

;; Calls the function numbered A.
;;
;; In: A = the function's number, HL = the text at its token
;; Out: HL = the text after the function, Accumulator = the value
;; Also: NTMRND (GWBAS)
.proc CallNumberedFunction
    LD B,0
    RLCA                                ; BC = its offset in FunctionTable
    LD C,A
    PUSH BC
    RST $10                             ; GetNextCharacter
    LD A,C
    CP 5                                ; LEFT$, RIGHT$ or MID$?
    JR NC,CallWithOneArgument
    CALL EvaluateAfterParenthesis       ; the string
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL CheckString
    EX DE,HL
    LD HL,[Accumulator+2]               ; its descriptor
    EX [SP],HL                          ; under the offset
    PUSH HL
    EX DE,HL
    CALL EvaluateByte                   ; E = the number
    EX DE,HL                            ; DE = the text, HL = the number
    EX [SP],HL                          ; stack the number, HL = the offset
    JR DispatchFunction::ThroughTable
.endproc

;; Evaluates a function's argument in parentheses, in single precision where needed, and calls it.
;;
;; In: HL = the text at the parenthesis, the function's offset on the stack
;; Out: HL = the text after the function, Accumulator = the value
;; Also: OKNORM (GWBAS)
.proc CallWithOneArgument
    CALL EvaluateParenthesized
    EX [SP],HL                          ; stack the text, HL = the offset
    LD A,L
    CP $0C                              ; SGN, INT and ABS take any type
    JR C,DispatchFunction
    CP $1B                              ; SQR to ATN take singles
    CALL HookMathFunction               ; past ATN
    JR NC,DispatchFunction
    RST $28                             ; carry for anything but a double
    PUSH HL
    CALL C,CdblFunction
    POP HL
.endproc

;; Calls the function at offset HL in <FunctionTable>, returning through <ApplyMinus::RestoreText>.
;;
;; In: HL = the offset, the text pointer on the stack
;; Entry: ThroughTable = calls it without returning through <ApplyMinus::RestoreText>
;; Also: NOTFRF (GWBAS)
.proc DispatchFunction
    LD DE,ApplyMinus::RestoreText       ; restore the text pointer after
    PUSH DE

    ;; Also: FINGO (GWBAS)
    ThroughTable:
    LD BC,FunctionTable
    CALL HookFunctionCall
.endproc

;; Jumps to the address in the table at BC, entry HL.
;;
;; In: BC = the table, HL = the entry's offset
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
;; In: A = the character after the E, D = the exponent's sign flag, HL = the text
;; Out: D = one less for a minus, zero = set for a sign, else HL = the text before the character
;; Also: MINPLS (GWBAS)
.proc ReadExponentSign
    DEC D                               ; assume minus
    CP TOKEN_MINUS                      ; the - token
    RET Z
    CP '-'
    RET Z
    INC D                               ; plus
    CP '+'
    RET Z
    CP TOKEN_PLUS                       ; the + token
    RET Z
    DEC HL                              ; no sign: read the digit again
    RET
.endproc

;; Turns a comparison's result into -1 for true or 0 for false, by the relations written.
;;
;; Continues at <ApplyNextOperator> with <Accumulator> = the integer result.
;;
;; In: A = the comparison: 1 for less, 0 for equal, -1 for greater, the mask from <ReadRelations> on the stack
;; Also: DOCMP (GWBAS)
.proc ApplyRelation
    INC A                               ; 1 2 4 for > = <
    ADC A,A
    POP BC                              ; B = the mask
    AND B                               ; any match?
    ADD A,$FF                           ; carry if so
    SBC A,A                             ; -1 or 0
    CALL ByteToInteger                  ; as an integer
    JR ResumeOperators
.endproc

;; Evaluates NOT: its operand, at a precedence just below the relations, complemented as an integer.
;;
;; Continues at <ApplyNextOperator> with <Accumulator> = the result.
;;
;; In: HL = the text at the NOT
;; Also: NOTER (GWBAS)
.proc ApplyNot
    LD D,$5A                            ; precedence 90: NOT A=B is NOT (A=B)
    CALL EvaluateExpression::NextOperand
    CALL CintFunction
    LD A,L
    CPL
    LD L,A
    LD A,H
    CPL
    LD H,A
    LD [Accumulator+2],HL
    POP BC                              ; drop EvaluateOperand's return: the text pointer is in Scratch2
.endproc

;; Goes back to <ApplyNextOperator>, to apply the operator after the operand.
;; Also: RETAPG (GWBAS)
.proc ResumeOperators
    JP ApplyNextOperator
.endproc

;; Applies AND, OR, XOR, EQV, IMP, MOD or \ to the integer on the stack and the <Accumulator>.
;;
;; The operator's precedence in B tells which: 40 IMP, 50 EQV, 60 XOR, 70 OR, 80 AND, 122 MOD, 123 \.
;;
;; In: B = the precedence, the left operand on the stack
;; Out: Accumulator = the integer result
;; Also: DANDOR (GWBAS)
.proc ApplyIntegerLogic
    LD A,B
    PUSH AF
    CALL CintFunction                   ; HL = the right operand
    POP AF
    POP DE                              ; DE = the left one
    CP 'z'                              ; MOD
    JP Z,ModuloIntegers
    CP '{'                              ; \
    JP Z,DivideToInteger
    LD BC,ReturnByte::ReturnWord        ; A and L become the result
    PUSH BC
    CP 'F'                              ; OR?
    JR NZ,ApplyAnd
    LD A,E
    OR L
    LD L,A
    LD A,H
    OR D
    RET
.endproc

;; Applies AND, or tries the next operator, for <ApplyIntegerLogic>.
;;
;; In: A = the precedence, DE, HL = the operands
;; Out: A, L = the result
;; Also: NOTOR (GWBAS)
.proc ApplyAnd
    CP 'P'                              ; AND?
    JR NZ,ApplyXor
    LD A,E
    AND L
    LD L,A
    LD A,H
    AND D
    RET
.endproc

;; Applies XOR, or tries the next operator, for <ApplyIntegerLogic>.
;;
;; In: A = the precedence, DE, HL = the operands
;; Out: A, L = the result
;; Also: NOTAND (GWBAS)
.proc ApplyXor
    CP '<'                              ; XOR?
    JR NZ,ApplyEqv
    LD A,E
    XOR L
    LD L,A
    LD A,H
    XOR D
    RET
.endproc

;; Applies EQV, or IMP, for <ApplyIntegerLogic>.
;;
;; In: A = the precedence, DE, HL = the operands
;; Out: A, L = the result
;; Also: NOTXOR (GWBAS)
.proc ApplyEqv
    CP '2'                              ; EQV?
    JR NZ,ApplyImp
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
;; In: DE = the left operand, HL = the right one
;; Out: A, L = the result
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

;; Returns a size from 0 to 65535 as a single-precision number.
;; In: HL, DE = the end and the start, carry = clear for <OR A>'s sake
;; Out: Accumulator = HL - DE
.proc ReturnDifference
    OR A
    SBC HL,DE
    JP UnsignedToSingle
.endproc

;; Returns LPOS: the printer's column, from 1.
;;
;; Out: Accumulator = the column, an integer
;; Also: LPOS (GWBAS)
.proc LposFunction
    LD A,[PrinterColumn]
    JR ReturnByte
.endproc

;; Returns POS: the cursor's column, from 1.
;;
;; Out: Accumulator = the column, an integer
;; Entry: ReturnColumn = returns A plus one
;; Also: POS (GWBAS)
.proc PosFunction
    LD A,[ScreenColumn]
.endproc

;; Returns the byte in A as an integer in the <Accumulator>.
;;
;; In: A = the byte
;; Out: Accumulator = the integer, ValueType = 2
;; Entry: ReturnWord = returns A and L as the high and low bytes
;; Also: SNGFLT (GWBAS)
.proc ReturnByte
    LD L,A
    XOR A

    ;; Also: GIVINT (GWBAS)
    ReturnWord:
    LD H,A
    JP CintFunction::StoreInteger
.endproc

;; Calls a USR function: its routine gets the argument in the <Accumulator> and returns through <PopHlAndReturn>.
;;
;; The routine is entered with A = the argument's type, HL = the address of the <Accumulator>, and DE = a string
;; argument's descriptor.
;;
;; In: HL = the text at the USR token
;; Out: HL = the text after the function, Accumulator = the value the routine leaves
;; Also: USRFN (GWBAS)
.proc CallUserRoutine
    CALL FindUserRoutine                ; DE = the UserFunctions entry
    PUSH DE
    CALL EvaluateParenthesized          ; the argument
    EX [SP],HL                          ; keep the text, HL = the entry
    LD E,[HL]                           ; DE = the routine
    INC HL
    LD D,[HL]
    LD HL,PopHlAndReturn                ; return to restore the text pointer
    PUSH HL
    PUSH DE                             ; the routine, run by the RET
    LD A,[ValueType]
    PUSH AF
    CP 3                                ; a string's temporary is freed
    CALL Z,FreeAccumulatorString
    POP AF                              ; A = the type
    EX DE,HL                            ; DE = the descriptor
    LD HL,Accumulator
    RET
.endproc

;; Reads the digit after USR or DEF USR and finds its entry in <UserFunctions>.
;;
;; In: HL = the text at the USR token
;; Out: DE = the entry, HL = the text after the digit
;; Entry: FromOffset = the entry at offset BC
;; Also: SCNUSR (GWBAS)
.proc FindUserRoutine
    RST $10                             ; GetNextCharacter
    LD BC,0                             ; USR alone is USR0
    CP $1B                              ; a one-digit constant, $11 to $1A?
    JR NC,FromOffset
    CP $11
    JR C,FromOffset
    RST $10                             ; GetNextCharacter
    LD A,[ConstantValue]                ; its value
    OR A
    RLA                                 ; two bytes an entry
    LD C,A

    ;; Also: NOARGU (GWBAS)
    FromOffset:
    EX DE,HL
    LD HL,UserFunctions
    ADD HL,BC
    EX DE,HL
    RET
.endproc

;; Runs DEF USR: sets a USR function's address.
;;
;; In: HL = the text at the USR token
;; Out: HL = the end of the statement
;; Errors: SN without the equal sign
;; Also: DEFUSR (GWBAS)
.proc DefUsrStatement
    CALL FindUserRoutine                ; DE = the entry
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateAddress                ; DE = the address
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
;; In: HL = the text after DEF, A = its first character
;; Out: HL = the end of the statement
;; Errors: ID in direct mode, SN
;; Also: DEF (GWBAS)
.proc DefStatement
    CP TOKEN_USR                        ; DEF USR
    JR Z,DefUsrStatement
    CALL ReadFunctionName               ; DE = the function's value
    CALL RejectDirectMode
    EX DE,HL
    LD [HL],E                           ; the text after the name
    INC HL
    LD [HL],D
    EX DE,HL
    LD A,[HL]
    CP '('                              ; parameters?
    JP NZ,DataStatement
    RST $10                             ; GetNextCharacter
.endproc

;; Creates the parameters of a DEF FN, then skips the rest of the statement.
;;
;; In: HL = the text at a parameter
;; Also: SCNLIS (GWBAS)
.proc CreateParameters
    CALL FindVariable
    LD A,[HL]
    CP ')'
    JP Z,DataStatement
    RST $08                             ; CheckNextCharacter
    .byte ','
    JR CreateParameters
.endproc

;; Calls a user function: binds the arguments to its parameters and evaluates its definition.
;;
;; Each argument is evaluated in the caller's context and converted to its parameter's type, then the parameters are
;; put in a new block (<NewParameters>), with the name of each. Once all are bound, the current block
;; (<Parameters>) is pushed with its <ParameterChain> link and <NewParameters> becomes <Parameters>,
;; so <FindVariable> finds the parameters first.
;;
;; In: HL = the text at the FN token
;; Out: HL = the text after the call, Accumulator = the value, of the function's type
;; Errors: UF for an undefined function, SN when the arguments and the parameters differ, FC when the
;;   parameter block would reach 100 bytes
;; Also: FNDOER (GWBAS)
.proc CallUserFunction
    CALL ReadFunctionName               ; DE = the function's value
    LD A,[ValueType]                    ; its type, with carry clear
    OR A
    PUSH AF
    LD [Scratch2],HL                    ; the text after the name
    EX DE,HL
    LD A,[HL]                           ; HL = the definition's text
    INC HL
    LD H,[HL]
    LD L,A
    LD A,H                              ; zero: never defined
    OR L
    JP Z,UndefinedUserFunction
    LD A,[HL]
    CP '('                              ; parameters?
    JP NZ,FinishArguments::NoParameters
    RST $10                             ; GetNextCharacter
    LD [Scratch3],HL                    ; the parameter list
    EX DE,HL
    LD HL,[Scratch2]                    ; the arguments must follow
    RST $08                             ; CheckNextCharacter
    .byte '('
    XOR A                               ; zero marks the last value to bind
    PUSH AF
    PUSH HL
    EX DE,HL
.endproc

;; Binds the next argument of an FN call: finds its parameter, evaluates the argument and keeps its value.
;;
;; In: HL = the parameter list, the argument list on the stack
;; Also: ASGMOR (GWBAS)
.proc BindNextArgument
    LD A,$80                            ; no arrays
    LD [SubscriptFlag],A
    CALL FindVariable                   ; DE = the parameter
    EX DE,HL
    EX [SP],HL                          ; stack it, HL = the argument
    LD A,[ValueType]                    ; the parameter's type
    PUSH AF
    PUSH DE
    CALL EvaluateExpression             ; the argument
    LD [Scratch2],HL
    POP HL
    LD [Scratch3],HL
    POP AF
    CALL ConvertToType                  ; to the parameter's type
    LD C,4
    CALL CheckStackRoom                 ; room for 8 bytes
    LD HL,$FFF8                         ; -8: the value goes on the stack
    ADD HL,SP
    LD SP,HL
    CALL StoreNumberAtHl
    LD A,[ValueType]
    PUSH AF
    LD HL,[Scratch2]
    LD A,[HL]
    CP ')'                              ; the last argument
    JR Z,StoreParameters
    RST $08                             ; CheckNextCharacter
    .byte ','
    PUSH HL
    LD HL,[Scratch3]
    RST $08                             ; then another parameter too
    .byte ','
    JR BindNextArgument
.endproc

;; Notes the parameter just bound in <NewParameters>'s length, then binds the next value on the stack.
;;
;; The new length is on the stack.
;; Also: POPAS2 (GWBAS)
.proc KeepParameter
    POP AF
    LD [NewParametersLength],A
.endproc

;; Binds the values on the stack to their parameters in <NewParameters>, from the last, until the zero type.
;;
;; The stack holds each value's type, the value in 8 bytes, then its parameter.
;; Also: POPASG (GWBAS)
.proc StoreParameters
    POP AF                              ; the type
    OR A
    JR Z,FinishArguments
    LD [ValueType],A
    LD HL,0
    ADD HL,SP
    CALL LoadNumber                     ; the value into the Accumulator
    LD HL,8
    ADD HL,SP
    LD SP,HL
    POP DE                              ; DE = the parameter
    LD L,3                              ; L = the name's size
    DEC DE                              ; back over the name's two characters, to the type
    DEC DE
    DEC DE
    LD A,[ValueType]
    ADD A,L                             ; B = the entry's size
    LD B,A
    LD A,[NewParametersLength]
    LD C,A                              ; C = NewParameters's length
    ADD A,B
    CP 'd'                              ; 100 bytes or more do not fit
    JP NC,IllegalFunctionCall
    PUSH AF                             ; the new length
    LD A,L
    LD B,0
    LD HL,NewParameters
    ADD HL,BC                           ; HL = its end
    LD C,A
    CALL CopyForward::CheckCount        ; copy the name
    LD BC,KeepParameter
    PUSH BC
    PUSH BC
    JP AssignValue::WithoutConversion   ; assign the value there
.endproc

;; Checks that the arguments and the parameters ended together, then evaluates the function.
;;
;; In: Work2 = the argument list, Work3 = the parameter list
;; Also: FINASG (GWBAS)
.proc FinishArguments
    LD HL,[Scratch2]
    RST $10                             ; past the )
    PUSH HL
    LD HL,[Scratch3]
    RST $08                             ; CheckNextCharacter
    .byte ')'
    .byte $3E                           ; LD A,n: skips the next byte
    NoParameters:
    PUSH DE
    LD [Scratch3],HL                    ; the definition's
    LD A,[ParametersLength]             ; Parameters and its 4 bytes of header
    ADD A,4
    PUSH AF
    RRCA
    LD C,A
    CALL CheckStackRoom                 ; room on the stack
    POP AF
    LD C,A
    CPL                                 ; HL = SP less the size
    INC A
    LD L,A
    LD H,$FF
    ADD HL,SP
    LD SP,HL
    PUSH HL
    LD DE,ParameterChain                ; push ParameterChain, ParametersLength and Parameters
    CALL CopyForward::CheckCount
    POP HL
    LD [ParameterChain],HL              ; link to them
    LD HL,[NewParametersLength]         ; NewParameters becomes Parameters
    LD [ParametersLength],HL
    LD B,H
    LD C,L
    LD HL,Parameters
    LD DE,NewParameters
    CALL CopyForward::CheckCount
    LD H,A                              ; NewParameters empty
    LD L,A
    LD [NewParametersLength],HL
    LD HL,[FunctionDepth]               ; one more function active
    INC HL
    LD [FunctionDepth],HL
    LD A,H
    OR L
    LD [InFunction],A
    LD HL,[Scratch3]
    CALL EvaluateAfterEqual             ; the definition
    DEC HL
    RST $10                             ; which must end there
    JP NZ,SyntaxError
    RST $28                             ; TestValueType
    JR NZ,RestoreParameters
    LD DE,NewDescriptor                 ; a string in a temporary is safe
    LD HL,[Accumulator+2]
    RST $20                             ; CompareHlDe
    JR C,RestoreParameters
    CALL CopyString                     ; else copy it
    CALL MakeTemporary::FromDe
.endproc

;; Restores the caller's parameter block from the stack, then converts the result to the function's type.
;;
;; In: PreviousParameters = the saved block, the caller's text and the function's type above it on the stack
;; Also: NOCPRS (GWBAS)
.proc RestoreParameters
    LD HL,[ParameterChain]              ; the saved block
    LD D,H
    LD E,L
    INC HL
    INC HL
    LD C,[HL]                           ; BC = its length and header
    INC HL
    LD B,[HL]
    INC BC
    INC BC
    INC BC
    INC BC
    LD HL,ParameterChain                ; back into ParameterChain and on
    CALL CopyForward::CheckCount
    EX DE,HL                            ; drop it from the stack
    LD SP,HL
    LD HL,[FunctionDepth]               ; one function less
    DEC HL
    LD [FunctionDepth],HL
    LD A,H
    OR L
    LD [InFunction],A
    POP HL                              ; the caller's text
    POP AF                              ; the function's type
.endproc

;; Converts the <Accumulator> to the type in A through <TypeConversions>.
;;
;; In: A = the type
;; Out: Accumulator = the value, of that type
;; Errors: TM for a string to a number or a number to a string, OV past the integer range
;; Keeps: HL
;; Also: DOCNVF (GWBAS)
.proc ConvertToType
    PUSH HL
    AND $07                             ; 8 becomes 0
    LD HL,TypeConversions
    LD C,A
    LD B,0
    ADD HL,BC
    CALL JumpThroughTable
    POP HL
    RET
.endproc

;; Copies BC bytes from DE to HL, forward.
;;
;; In: DE = the source, HL = the destination, BC = the count
;; Out: DE, HL = past the bytes, BC = 0, A = 0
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
    JR NZ,CopyForward
    RET
.endproc

;; Gives an ID error in direct mode.
;;
;; Keeps: BC, DE, HL
;; Errors: ID
;; Also: ERRDIR (GWBAS)
.proc RejectDirectMode
    PUSH HL
    LD HL,[CurrentLine]                 ; direct mode is line 65535
    INC HL
    LD A,H
    OR L
    POP HL
    RET NZ
    LD E,ERROR_ILLEGAL_DIRECT           ; Illegal direct
    JP ReportError
.endproc

;; Requires FN, then finds the function's variable: its name with bit 7 set in the first letter.
;;
;; In: HL = the text at the FN token
;; Out: DE = the function's value, HL = the text after the name, ValueType = its type
;; Errors: SN without FN
;; Also: GETFNM (GWBAS)
.proc ReadFunctionName
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_FN
    LD A,$80                            ; no arrays
    LD [SubscriptFlag],A
    OR [HL]                             ; C = the first letter, bit 7 set
    LD C,A
    JP FindVariable::KeepDimFlag
.endproc

;; Runs `MID$` on the left of an assignment, the one function allowed there.
;;
;; In: A = the token less <TOKEN_END>, <TOKEN_FUNCTION> less <TOKEN_END> for a function, HL = the text at it
;; Errors: SN for anything but `MID$`
.proc MidStatement
    CP TOKEN_FUNCTION-TOKEN_END         ; a function?
    JR NZ,NotStatement
    INC HL
    LD A,[HL]
    INC HL
    CP FUNCTION_MID                     ; MID$
    JP Z,AssignMid
    CP FUNCTION_STRIG
    JP Z,TriggerStatement
    CP FUNCTION_INT                     ; INTERVAL is INT, `ER` and VAL
    JP Z,IntervalStatement
    CALL HookMidStatement
    NotStatement:
    JP SyntaxError
.endproc

;; TODO WidthStatement
.proc WidthStatement
    CALL EvaluateByte
    CALL HookWidthStatement
    AND A
    JR Z,CheckResult
    LD A,[TextMode]
    AND A
    LD A,E
    JR Z,CheckLimit
    CP 33
    JR NC,CheckResult
    CheckLimit:
    CP 41
    CheckResult:
    JP NC,IllegalFunctionCall
    LD A,[LineLength]
    CP E
    RET Z
    LD A,CHAR_CLEAR_SCREEN
    RST $18                             ; PrintCharacter
    LD A,E
    LD [LineLength],A
    LD A,[TextMode]
    DEC A
    LD A,E
    JR NZ,Columns40
    LD [LineLength32],A
    JR SetZones
    Columns40:
    LD [LineLength40],A
    SetZones:
    LD A,CHAR_CLEAR_SCREEN
    RST $18                             ; PrintCharacter
    LD A,E
.endproc

;; Works out the column of the last 14-column print zone a line of a given width can start a comma's item in.
;;
;; In: A, E = the width
;; Out: A = the width less its remainder by 14, less 14
.proc FindLastZone
    SUB $0E                             ; the remainder by 14, less 14
    JR NC,FindLastZone
    ADD A,$1C                           ; the remainder plus 14
    CPL                                 ; negated
    INC A
    ADD A,E
    LD [LastCommaColumn],A
    RET
.endproc

;; Evaluates the expression after the next character as an integer.
;;
;; In: HL = the text, at the character before the expression's
;; Out: DE = the integer, HL = the text after it, A = D, zero = set if it is 0-255,
;;   negative = set if it is negative
;; Errors: OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETINT (GWBAS)
.proc SkipAndEvaluateInteger
    RST $10                             ; GetNextCharacter
.endproc

;; Evaluates the expression at HL as an integer.
;;
;; In: HL = the text at the expression
;; Out: DE = the integer, HL = the text after it, A = D, zero = set if it is 0-255,
;;   negative = set if it is negative
;; Errors: OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETIN2 (GWBAS)
.proc EvaluateInteger
    CALL EvaluateExpression
.endproc

;; Converts the value in the <Accumulator> to an integer in DE.
;;
;; In: Accumulator = the value, HL = the text
;; Out: DE = the integer, A = D, zero = set if it is 0-255, negative = set if it is negative
;; Keeps: HL
;; Errors: OV past the integer range, TM for a string
;; Also: INTFR2 (GWBAS)
.proc ConvertToInteger
    PUSH HL
    CALL CintFunction                   ; HL = the integer
    EX DE,HL
    POP HL
    LD A,D                              ; flags for the high byte
    OR A
    RET
.endproc

;; Evaluates the expression after the next character as a byte.
;;
;; In: HL = the text, at the character before the expression's
;; Out: A, E = the byte, HL = the text after it, zero = set at the end of the statement
;; Errors: Illegal function call past 255
;; Entry: EvaluateByte = HL at the expression's first character, ConvertToByte = the value is in the <Accumulator>
.proc SkipAndEvaluateByte
    RST $10                             ; GetNextCharacter
.endproc

;; Evaluates the expression at HL as a byte.
;;
;; In: HL = the text at the expression
;; Out: A, E = the byte, HL = the text after it, zero = set at the end of the statement
;; Errors: FC past 255 or negative, OV past the integer range, and the errors of <EvaluateExpression>
;; Also: GETBYT (GWBAS)
.proc EvaluateByte
    CALL EvaluateExpression
.endproc

;; Converts the value in the <Accumulator> to a byte, and reads the character at HL again.
;;
;; In: Accumulator = the value, HL = the text
;; Out: A, E = the byte, HL = the text, past any spaces, zero = set at the end of the statement
;; Errors: FC past 255 or negative, OV past the integer range, TM for a string
;; Also: CONINT (GWBAS)
.proc ConvertToByte
    CALL ConvertToInteger
    JP NZ,IllegalFunctionCall           ; past 255
    DEC HL                              ; flags for the character after it
    RST $10                             ; GetNextCharacter
    LD A,E
    RET
.endproc

;; MBASIC 5.21: LIST, DELETE, PEEK AND POKE, RENUM AND OPTION BASE
;;
;; The program-listing half of Microsoft's BINTRP, GW-BASIC's GWLIST.ASM with the PEEK, POKE, RENUM (RESEQ)
;; and OPTION BASE code that GW-BASIC keeps at the end of GWMAIN.ASM. In order:
;;
;; - <LlistStatement> and <ListStatement> parse a line range (<ReadLineRange>) and print each line of it in
;;   <ListLines>: the line number, then the line expanded by <ExpandLine> into <LineBuffer> and printed by
;;   <PrintExpandedLine>.
;; - <ExpandLine> is the detokenizer. It copies the crunched line into <LineBuffer>, spells out each reserved word by
;;   searching the reserved word lists (<WordsA> on, in Tables.asm) for its token, and turns each embedded constant
;;   back into text through <FormatNumber>, <FormatOctal> or <FormatHex> (<ExpandConstant>). <KeepText> remembers what
;;   was stored last, so a space goes between a word and a name or number, but not between operators. EDIT
;;   (Console.asm) uses it too.
;; - <DeleteStatement> removes a range of lines, printing Ok first, through <RemoveText>, which closes the gap in the
;;   text.
;; - <PeekFunction> and <PokeStatement>, with <EvaluateAddress> and <ConvertToAddress>, which read an address from
;;   -32768 to 65535.
;; - <RenumStatement> renumbers lines (RESEQ), checking the new numbers, then fixes every line number in the program
;;   with <ConvertLinesToPointers>. <ConvertLinesToPointers> and <ConvertLinesToPointers::ToNumbers> convert the
;;   program's line number constants (<LINE_NUMBER>) to pointers (<LINE_POINTER>) and back, and print "Undefined line"
;;   for a reference to a missing line; <RestoreLineNumbers> converts back if pointers exist.
;; - <OptionStatement> sets OPTION BASE 0 or 1, before any array exists.
;; - <PrintToConsole> and <PrintCharacterToConsole> print a message straight to the console, for the math package's
;;   overflow message.
;;
;; Runs at $2084-$2486. The main entry points are <ListStatement>, <LlistStatement>, <DeleteStatement>,
;; <RenumStatement>, <OptionStatement>, <PeekFunction> and <PokeStatement> from the dispatch tables, and <ExpandLine>,
;; <PrintExpandedLine>, <RemoveText>, <ConvertLinesToPointers::ToNumbers>, <RestoreLineNumbers> and <ConvertToAddress>
;; for other modules.
;; Runs LLIST, listing the program to the printer.
;;
;; Sets <PrinterOutput> to send the output to the printer, then lists as LIST does.
;;
;; In: HL = the text after LLIST, zero = set at the end of the statement
;; Also: LLIST (GWBAS)
.proc LlistStatement
    LD A,1                              ; output goes to the printer
    LD [PrinterOutput],A
.endproc

;; TODO ListStatement
.proc ListStatement
    CALL HookListStatement
    POP BC                              ; drop the return to NextStatement
    CALL ReadLineRange                  ; BC = the first line, the last line number stacked
    PUSH BC
.endproc

;; Prints the line at the top of the stack, and the lines after it up to the number under it.
;;
;; The stack holds the line to list, then the last line number of the range. Stops at the end of the
;; program (<ReadyForCommand>) or past the range (<ShowReady>), or on CTRL+STOP.
;; Also: LIST4 (GWBAS)
.proc ListLines
    LD HL,$FFFF                         ; CTRL+STOP must not set up CONT
    LD [CurrentLine],HL
    POP HL                              ; HL = the line
    POP DE                              ; DE = the last line number
    LD C,[HL]                           ; BC = the link to the next line
    INC HL
    LD B,[HL]
    INC HL
    LD A,B                              ; a zero link ends the program
    OR C
    JP Z,ReadyForCommand
    CALL Bios::IsFileOutput             ; unless listing to a file,
    CALL Z,Bios::CheckBreak             ; stop at a CTRL+STOP
    PUSH BC                             ; keep the link
    LD C,[HL]                           ; BC = the line's number
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    EX [SP],HL                          ; HL = the line number, the text pointer stacked
    EX DE,HL                            ; HL = the last line number, DE = this one
    RST $20                             ; past the range?
    POP BC                              ; BC = the text pointer
    JP C,ShowReady                      ; past it: done
    EX [SP],HL                          ; stack the last line number, HL = the link
    PUSH HL
    PUSH BC
    EX DE,HL                            ; HL = the line number
    LD [DotLine],HL                     ; the current line for EDIT and LIST .
    CALL PrintInteger
    POP HL                              ; HL = the line's text
    LD A,[HL]
    CP 9                                ; a tab after the number needs no space
    JR Z,PrintLine
    LD A,' '
    RST $18                             ; PrintCharacter

    ;; Also: NOSPAL (GWBAS)
    PrintLine:
    CALL ExpandLine                     ; expand the line into LineBuffer
    LD HL,LineBuffer
    CALL PrintExpandedLine
    CALL PrintNewLine                   ; end the line
    JR ListLines
.endproc

;; Prints the zero-terminated text at HL, as a line from <ExpandLine>.
;;
;; A line feed is followed by a carriage return (<PrintWithNewLines>).
;;
;; In: HL = the text
;; Out: HL = the zero at its end
;; Also: LISPRT (GWBAS)
.proc PrintExpandedLine
    LD A,[HL]
    OR A
    RET Z
    CALL PrintListCharacter             ; print it
    INC HL
    JR PrintExpandedLine
.endproc
