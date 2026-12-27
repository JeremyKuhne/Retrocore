; retrocore: style=strict

;; Evaluates expressions, and calls the built-in functions and the user's own.
;;
;; <EvaluateExpression> leaves the value of an expression in the accumulator. <EvaluateOperand> reads one operand, and
;; <ApplyNextOperator> compares the precedence of the operator after it with that of the operator waiting on the stack.
;; An operator that binds tighter pushes its left operand and evaluates its right one first. Numbers of different types
;; are brought to the wider type (<MatchTypes>).
;;
;; The module also has `DEF FN`, `DEF USR` and `DEF SEG`, `INP`, `OUT`, `WAIT` and `WIDTH`.

;; Evaluates the expression at BX into the accumulator.
;;
;; In: BX = the text, at the expression
;; Out: BX = the text after the expression, AccumulatorLow = the value, or the address of a string's descriptor,
;;     ValueType = its type: 2 for an integer, 3 for a string, 4 for a single, 8 for a double
;; Errors: Missing operand, Syntax error, Type mismatch, and the errors of the operators and functions in it
;; Also: FRMEVL (GWBAS)
.proc EvaluateExpression
    dec bx                              ; <EvaluateOperand> starts after BX
    ; Falls into <AfterCharacter>.
.endproc

;; Evaluates the expression after the character at BX.
;;
;; In: BX = the text, just before the expression
;; Out: BX = the text after the expression, AccumulatorLow = the value, ValueType = its type
;; Also: FRMCHK (GWBAS)
.proc AfterCharacter
    mov dh, 0                           ; every operator binds tighter than 0
    ; Falls into <NextOperand>.
.endproc

;; Evaluates an operand and the operators after it that bind tighter than the precedence in DH.
;;
;; In: BX = the text, just before the operand, DH = the precedence
;; Out: Work2 = the text at the first character it does not take, which BX has too if the precedence was 0, CH = the
;;     precedence, AccumulatorLow = the value, ValueType = its type
;; Errors: Out of memory when the stack is full, and the errors of <EvaluateExpression>
;; Also: LPOPER (GWBAS)
.proc NextOperand
    push dx                             ; keep the precedence
    mov cl, 1                           ; room for one word, and what is always kept free
    call CheckStackRoom
    int $9D                             ; a hook for Disk and Advanced BASIC
    call EvaluateOperand
    xor al, al
    mov [OverflowPrint], al             ; zero: print every overflow message
    ; Falls into <ContinueExpression>.
.endproc

;; Goes on with an expression after an operand.
;;
;; <JoinStrings> gets here too, from <MakeTemporary>, with the joined string as an operand.
;;
;; In: BX = the text after the operand, the precedence of the waiting operator on the stack
;; Also: TSTOP (GWBAS)
.proc ContinueExpression
    mov [Work2], bx
    ; Falls into <ApplyNextOperator>.
.endproc

;; Looks at the character after an operand, and applies the operator there, or ends the expression.
;;
;; It returns when the operator binds no tighter than the waiting one, which the caller then applies first.
;;
;; In: Work2 = the text after the operand, the precedence of the waiting operator in the high byte of the word on the
;;     stack
;; Out: Work2 = the text at the first character it does not take, which BX has too if the waiting precedence is 0,
;;     CH = that precedence
;; Also: RETAOP (GWBAS)
.proc ApplyNextOperator
    mov bx, [Work2]
    pop cx                              ; CH = the precedence of the waiting operator
    mov al, [bx]
    mov [Work3], bx                     ; the place of the operator
    cmp al, TOKEN_GREATER               ; the first operator token
    jae CheckOperator
    ; Falls into <ReturnFromExpression>.
.endproc

;; Returns, because the expression ends here or the waiting operator comes first.
.proc ReturnFromExpression
    ret
.endproc

;; Tells a relation, the + of two strings and the other operators apart.
;;
;; In: AL = the token, at least that of >, BX = the text at it, CH = the precedence of the waiting operator
.proc CheckOperator
    cmp al, TOKEN_PLUS                  ; below it are the relations >, = and <
    jb ReadRelations
    sub al, TOKEN_PLUS                  ; the number of the operator, 0 for +
    mov dl, al
    jne DeferOperator
    mov al, [ValueType]
    cmp al, 3                           ; a string?
    mov al, dl                          ; the flags stay
    jne DeferOperator
    jmp JoinStrings
.endproc

;; Applies an arithmetic or logical operator, if it binds tighter than the waiting one: pushes its left operand, and
;; evaluates its right one.
;;
;; In: AL, DL = the operator: +, -, *, /, ^, AND, OR, XOR, EQV, IMP, MOD and \ are 0 to 11, CH = the precedence of the
;;     waiting operator, AccumulatorLow = the left operand
;; Also: NTPLUS (GWBAS)
.proc DeferOperator
    cmp al, $0C                         ; past the last operator: the expression ends
    jae ReturnFromExpression
    mov bx, OperatorPrecedence-ROM_BASE
    mov dh, 0
    add bx, dx
    mov al, ch
    cs
    mov dh, [bx]                        ; DH = the precedence of this operator
    cmp al, dh
    jae ReturnFromExpression
    push cx                             ; the waiting precedence again

    ; Once the operator is applied, <ApplyNextOperator> looks at what follows.
    mov cx, ApplyNextOperator-ROM_BASE
    push cx
    mov al, dh
    int $9E                             ; a hook for Disk and Advanced BASIC
    cmp al, $7F                         ; 127: ^, in single precision
    je PushPowerOperand
    cmp al, $51                         ; 80 or less: AND, OR, XOR, EQV and IMP, in integers
    jb PushIntegerOperand
    and al, $FE                         ; 122 and 123: MOD and \, in integers too
    cmp al, $7A
    je PushIntegerOperand
    ; Falls into <PushNumber>.
.endproc

;; Pushes the accumulator as the left operand of an operator, then evaluates the right one. <ApplyOperator> applies the
;; operator.
;;
;; It pushes two bytes for an integer, four for a single and eight for a double, and above them a word with the type
;; and the operator.
;;
;; In: DH = the precedence of the operator, DL = the operator
;; Errors: Type mismatch for a string
;; Also: NUMREL (GWBAS)
.proc PushNumber
    mov al, [ValueType]
    sub al, 3                           ; zero for a string
    jne IsNumber
    jmp TypeMismatchError
    IsNumber:
    or al, al                           ; sign = set for an integer, parity = odd for a single
    push word [AccumulatorLow]
    jns PushHighHalf
    jmp PushType                        ; an integer is complete
    PushHighHalf:
    push word [AccumulatorHigh]
    jp PushLowHalf
    jmp PushType                        ; a single is complete
    PushLowHalf:
    push word [AccumulatorDoubleLow]
    push word [AccumulatorMiddle]

    ;; Also: VPUSHD (GWBAS)
    PushType:
    ; CH = the type, CL = the operator.
    add al, 3
    mov cl, dl
    mov ch, al
    push cx
    mov cx, ApplyOperator-ROM_BASE
    ; Falls into <EvaluateRightOperand>.
.endproc

;; Evaluates the right operand of an operator, and then goes to the routine in CX.
;;
;; In: CX = the address of the routine, DH = the precedence of the operator, Work3 = the text at the operator
;; Also: FINTMP (GWBAS)
.proc EvaluateRightOperand
    push cx
    mov bx, [Work3]
    jmp NextOperand
.endproc

;; Gathers the relational operators after an operand into a mask in DH: 1 for >, 2 for = and 4 for <.
;;
;; In: AL = the first token, BX = the text at it
;; Out: DH = the mask, at <FinishRelation>
;; Errors: Syntax error when the same one comes twice
;; Also: DORELS (GWBAS)
.proc ReadRelations
    mov dh, 0

    ;; Also: LOPREL (GWBAS)
    NextRelation:
    sub al, TOKEN_GREATER               ; 0, 1 and 2 for >, = and <
    jb FinishRelation
    cmp al, 3
    jae FinishRelation

    ; Make that 1, 2 and 4: carry is set for 0 only, and comes in at the low end.
    cmp al, 1
    rcl al, 1
    xor al, dh                          ; the mask gets smaller if the bit was there already
    cmp al, dh
    mov dh, al
    jae KeepMask
    jmp SyntaxError
    KeepMask:
    mov [Work3], bx                     ; the place of the last operator
    call GetNextCharacter
    jmps NextRelation
.endproc

;; Pushes the left operand of ^ in single precision, then evaluates the right one. <RaiseToPower> applies the operator.
;;
;; In: AccumulatorLow = the left operand
;; Also: EXPSTK (GWBAS)
.proc PushPowerOperand
    call CsngFunction
    call PushSingle
    mov cx, RaiseToPower-ROM_BASE
    mov dh, $7F                         ; the precedence of ^
    jmps EvaluateRightOperand
.endproc

;; Pushes the left operand of AND, OR, XOR, EQV, IMP, MOD or \ as an integer, then evaluates the right one.
;; <ApplyIntegerLogic> applies the operator.
;;
;; In: DH = the precedence of the operator, which also tells which one it is
;; Also: ANDORD (GWBAS)
.proc PushIntegerOperand
    push dx
    call CintFunction                   ; BX = the integer
    pop dx
    push bx
    mov cx, ApplyIntegerLogic-ROM_BASE
    jmps EvaluateRightOperand
.endproc

;; Pushes the left operand of a relation, then evaluates the right one. <ApplyRelation> turns the result of the
;; comparison into true or false.
;;
;; Numbers are compared by <ApplyOperator>, with 4 as the operator, and strings by <CompareStringValues>.
;;
;; In: DH = the mask of the relations, CH = the precedence of the waiting operator
;; Also: FINREL (GWBAS)
.proc FinishRelation
    mov al, ch
    cmp al, $64                         ; relations have the precedence 100
    jb BindsTighter
    ret                                 ; the waiting operator comes first
    BindsTighter:
    push cx                             ; the waiting precedence
    push dx                             ; the mask
    mov dx, $6404                       ; DH = the precedence 100, DL = the operator 4
    mov bx, ApplyRelation-ROM_BASE
    push bx                             ; the return address for the comparison
    call TestValueType
    je StringRelation
    jmp PushNumber                      ; a number
    StringRelation:
    mov bx, [AccumulatorLow]            ; the string's descriptor
    push bx
    mov cx, CompareStringValues-ROM_BASE
    jmps EvaluateRightOperand
.endproc

;; Applies an arithmetic operator, or compares two numbers.
;;
;; When the types of the operands differ, <MatchTypes> brings them to the wider one. The routines for integers get the
;; left operand in DX and the right one in BX. Those for singles get the left one in CX and DX and the right one in the
;; accumulator. Those for doubles get the left one in the accumulator and the right one in <Argument>.
;;
;; In: AccumulatorLow = the right operand, on the stack a word with the operator and the type of the left operand, then
;;     the left operand
;; Errors: Type mismatch for a string on the right, and the errors of the operator
;; Also: APPLOP (GWBAS)
.proc ApplyOperator
    pop cx                              ; CH = the type on the left, CL = the operator
    mov al, cl
    mov [TokenizeState], al             ; keep the operator
    mov al, [ValueType]
    cmp al, ch                          ; the same type on both sides?
    jne MatchTypes
    cmp al, 2
    je ApplyIntegerOperator
    cmp al, 4
    jne CheckDouble
    jmp BothSingle
    CheckDouble:
    jae BothDouble
    ; Falls into <MatchTypes>.
.endproc

;; Finds the wider type of two operands, and converts the other operand to it.
;;
;; In: AL = the type of the right operand, CH = that of the left one
;; Errors: Type mismatch for a string on the right
;; Also: VALNSM (GWBAS)
.proc MatchTypes
    mov dh, al                          ; DH = the type on the right
    mov al, ch
    cmp al, 8                           ; a double on the left
    je ApplyDoubleOperator
    mov al, dh
    cmp al, 8                           ; a double on the right
    je ConvertLeftToDouble
    mov al, ch
    cmp al, 4                           ; a single on the left
    je ApplySingleOperator
    mov al, dh
    cmp al, 3                           ; a string on the right
    jne NotString
    jmp TypeMismatchError
    NotString:
    jae ConvertLeftToSingle             ; a single on the right
    ; Falls into <ApplyIntegerOperator>.
.endproc

;; Applies an operator to two integers, through <IntegerOperators>.
;;
;; In: CL = the operator, AccumulatorLow = the right operand, the left operand on the stack
;; Also: INTDPC (GWBAS)
.proc ApplyIntegerOperator
    mov bx, IntegerOperators-ROM_BASE
    mov ch, 0
    add bx, cx                          ; two bytes for each entry
    add bx, cx
    cs
    mov cl, [bx]                        ; CX = the address of the routine
    inc bx
    cs
    mov ch, [bx]
    pop dx                              ; DX = the left operand
    mov bx, [AccumulatorLow]            ; BX = the right operand
    push cx                             ; go to the routine
    ret
.endproc

;; Applies an operator whose left operand is a double: converts the right one to a double too.
;;
;; In: AccumulatorLow = the right operand, the left operand on the stack
;; Errors: Type mismatch for a string on the right
;; Also: STKDBL (GWBAS)
.proc ApplyDoubleOperator
    call CdblFunction
    ; Falls into <BothDouble>.
.endproc

;; Applies an operator to two doubles.
;;
;; In: AccumulatorLow = the right operand, the left operand on the stack
;; Also: DBLDPC (GWBAS)
.proc BothDouble
    call StoreInArgument                ; the right operand

    ; The left operand goes to the accumulator, its low half first.
    pop bx
    mov [AccumulatorMiddle], bx
    pop bx
    mov [AccumulatorDoubleLow], bx
    ; Falls into <LoadLeftSingle>.
.endproc

;; Pops a single, or the high half of a double, into the accumulator, and applies the operator to two doubles.
;;
;; In: SP = at the number, Argument = the right operand
.proc LoadLeftSingle
    pop cx                              ; CX and DX = the number
    pop dx
    call LoadCxDx
    ; Falls into <ApplyDoublePair>.
.endproc

;; Applies an operator to the accumulator and <Argument>, through <DoubleOperators>. It converts the accumulator to a
;; double first.
;;
;; In: AccumulatorLow = the left operand, Argument = the right one, a double
;; Also: SETDBL (GWBAS)
.proc ApplyDoublePair
    call CdblFunction
    mov bx, DoubleOperators-ROM_BASE
    ; Falls into <DispatchOperator>.
.endproc

;; Goes to the routine of the operator in <TokenizeState>.
;;
;; In: BX = the table with the routines' addresses
;; Also: DODSP (GWBAS)
.proc DispatchOperator
    mov al, [TokenizeState]
    rol al, 1                           ; two bytes for each entry

    ; Add AL to BX.
    add al, bl
    mov bl, al
    adc al, bh
    sub al, bl
    mov bh, al
    cs
    mov bx, [bx]
    jmp bx
.endproc

;; Applies an operator to an integer or single on the left and a double on the right.
;;
;; In: CH = the type of the left operand, AccumulatorLow = the right one, the left one on the stack
;; Also: FACDBL (GWBAS)
.proc ConvertLeftToDouble
    mov al, ch
    push ax
    call StoreInArgument                ; the right operand
    pop ax
    mov [ValueType], al                 ; the accumulator gets the left one, with its type
    cmp al, 4
    je LoadLeftSingle
    pop bx                              ; an integer
    mov [AccumulatorLow], bx
    jmps ApplyDoublePair
.endproc

;; Applies an operator whose left operand is a single: converts the right one to a single too.
;;
;; In: AccumulatorLow = the right operand, the left operand on the stack
;; Errors: Type mismatch for a string on the right
;; Also: STKSNG (GWBAS)
.proc ApplySingleOperator
    call CsngFunction
    ; Falls into <BothSingle>.
.endproc

;; Applies an operator to two singles.
;;
;; In: AccumulatorLow = the right operand, the left operand on the stack
.proc BothSingle
    pop cx                              ; CX and DX = the left operand
    pop dx
    ; Falls into <DispatchSingle>.
.endproc

;; Applies an operator to two singles, through <SingleOperators>.
;;
;; In: CX, DX = the left operand, AccumulatorLow = the right one
;; Also: SNGDO (GWBAS)
.proc DispatchSingle
    mov bx, SingleOperators-ROM_BASE
    jmps DispatchOperator
.endproc

;; Applies an operator to an integer on the left and a single on the right.
;;
;; In: AccumulatorLow = the right operand, the left one on the stack
;; Also: FACSNG (GWBAS)
.proc ConvertLeftToSingle
    pop bx                              ; BX = the left operand
    call PushSingle                     ; keep the right one
    call SingleFromBx                   ; make the left one a single,
    call GetCxDx                        ; in CX and DX

    ; Put the right operand back.
    pop bx
    mov [AccumulatorHigh], bx
    pop bx
    mov [AccumulatorLow], bx
    jmps DispatchSingle
.endproc

;; Divides two integers with /. The quotient is a single, so 1/3 is .3333333.
;;
;; In: DX = the dividend, BX = the divisor
;; Out: AccumulatorLow = the quotient, a single
;; Also: INTDIV (GWBAS)
.proc DivideIntegers
    push bx
    xchg bx, dx
    call SingleFromBx                   ; the dividend as a single
    pop bx
    call PushSingle
    call SingleFromBx                   ; the divisor as a single
    jmp DividePushedSingle
.endproc

;; Evaluates one operand into the accumulator: a constant, a variable, a function, or an expression in parentheses.
;;
;; In: BX = the text, just before the operand
;; Out: BX = the text after the operand, AccumulatorLow = the value, ValueType = its type
;; Errors: Missing operand at the end of the statement, and those of the operand
;; Also: EVAL (GWBAS)
.proc EvaluateOperand
    call GetNextCharacter
    jne CheckDigit
    jmp MissingOperand                  ; nothing there
    CheckDigit:
    jae CheckLetter
    jmp ParseNumber                     ; a digit starts a number that has not been made a constant
    CheckLetter:
    call IsLetter
    jb CheckConstant
    jmp LoadVariable                    ; a letter starts a variable
    CheckConstant:
    cmp al, $20                         ; below a space: a constant in the program
    jae CheckFunction
    jmp LoadSavedConstant
    CheckFunction:
    int $9F                             ; a hook for Disk and Advanced BASIC
    inc al                              ; $FF comes before the token of a function
    jne CheckPlus
    jmp CallFunction
    CheckPlus:
    dec al
    cmp al, TOKEN_PLUS                  ; a + does nothing
    je EvaluateOperand
    cmp al, TOKEN_MINUS
    jne CheckQuote
    jmp ApplyMinus
    CheckQuote:
    cmp al, '"'
    jne CheckNot
    jmp ScanQuotedString
    CheckNot:
    cmp al, TOKEN_NOT
    jne CheckRadix
    jmp ApplyNot
    CheckRadix:
    cmp al, '&'                         ; a constant such as &H1F
    jne CheckErr
    jmp ReadRadixConstant
    CheckErr:
    cmp al, TOKEN_ERR
    jne EvaluateErl
    call GetNextCharacter

    ; `ERR` is the code of the last error.
    mov al, [LastError]
    push bx
    call ReturnByte
    pop bx
    ret
.endproc

;; Evaluates `ERL`, the line of the last error, or goes on with the other tokens.
;;
;; In: AL = the token, BX = the text at it
;; Out: BX = the text after the operand, AccumulatorLow = the value
;; Also: NTERC (GWBAS)
.proc EvaluateErl
    cmp al, TOKEN_ERL
    jne EvaluateVarptr
    call GetNextCharacter
    push bx
    mov bx, [ErrorLine]
    call UnsignedToSingle               ; a single, because lines go up to 65529
    pop bx
    ret
.endproc

;; Evaluates `VARPTR`, or goes on with the other tokens. It gives the address of a variable's value, or of the control
;; block of a file for `VARPTR(#n)`.
;;
;; In: AL = the token, BX = the text at it
;; Out: BX = the text after the operand, AccumulatorLow = the address, an integer
;; Errors: Illegal function call for a simple variable that does not exist, Bad file number, Syntax error
;; Also: NTERL (GWBAS)
.proc EvaluateVarptr
    cmp al, TOKEN_VARPTR
    jne EvaluateTokenOperand
    call GetNextCharacter
    call CheckCharacter
    .byte '('
    cmp al, '#'                         ; a file?
    jne OfVariable
    call SkipAndEvaluateByte
    push bx
    call FindFile                       ; BX = the file's control block
    xchg bx, dx
    pop bx
    jmp ReturnAddress
    OfVariable:
    call FindExistingVariable           ; DX = the address, 0 if there is no such simple variable

    ;; Also: VARRET (GWBAS)
    ReturnAddress:
    call CheckCharacter
    .byte ')'
    push bx
    xchg bx, dx
    or bx, bx
    jne HaveAddress
    jmp IllegalFunctionCall
    HaveAddress:
    call StoreInteger
    pop bx
    ret
.endproc

;; Goes to the function that a token starts: `USR`, `INSTR`, `SCREEN`, `POINT`, `INKEY$`, `STRING$`, `INPUT$`, `CSRLIN`
;; or a user function. Anything else must be an expression in parentheses.
;;
;; In: AL = the token or character, BX = the text at it
;; Out: BX = the text after the operand, AccumulatorLow = the value, ValueType = its type
;; Also: NTVARP (GWBAS)
.proc EvaluateTokenOperand
    cmp al, TOKEN_USR
    jne CheckInstr
    jmp UsrFunction
    CheckInstr:
    cmp al, TOKEN_INSTR
    jne CheckScreen
    jmp InstrFunction
    CheckScreen:
    cmp al, TOKEN_SCREEN
    jne CheckPoint
    jmp ScreenFunction
    CheckPoint:
    cmp al, TOKEN_POINT
    jne CheckInkey
    jmp PointFunction
    CheckInkey:
    cmp al, TOKEN_INKEY
    jne CheckString
    jmp InkeyFunction
    CheckString:
    cmp al, TOKEN_STRING
    jne CheckInput
    jmp StringFunction
    CheckInput:
    cmp al, TOKEN_INPUT                 ; `INPUT$`
    jne CheckCsrlin
    jmp InputStringFunction
    CheckCsrlin:
    cmp al, TOKEN_CSRLIN
    jne CheckUserFunction
    jmp CsrlinFunction
    CheckUserFunction:
    cmp al, TOKEN_FN
    jne EvaluateParenthesized
    jmp CallUserFunction
.endproc

;; Evaluates an expression in parentheses.
;;
;; In: BX = the text, at the opening parenthesis
;; Out: BX = the text after the closing one, AccumulatorLow = the value, ValueType = its type
;; Errors: Syntax error without either parenthesis, and the errors of <EvaluateExpression>
;; Also: PARCHK (GWBAS)
.proc EvaluateParenthesized
    call EvaluateAfterParenthesis
    call CheckCharacter
    .byte ')'
    ret
.endproc

;; Evaluates the operand after a minus sign, and negates it.
;;
;; In: BX = the text, at the minus sign
;; Out: BX = the text after the operand, AccumulatorLow = the value
;; Errors: Type mismatch for a string
;; Also: DOMIN (GWBAS)
.proc ApplyMinus
    mov dh, $7D                         ; only ^ binds tighter, so -2^2 is -4
    call NextOperand
    mov bx, [Work2]                     ; the text after the operand
    push bx
    call NegateNumber
    ; Falls into <RestoreText>.
.endproc

;; Pops the text pointer and returns. The built-in functions return to it.
;;
;; In: SP = at the text pointer
;; Out: BX = the text pointer
;; Also: LABBCK (GWBAS)
.proc RestoreText
    pop bx
    ret
.endproc

;; Loads a variable into the accumulator. A string leaves the address of its descriptor in <AccumulatorLow>.
;;
;; In: BX = the text, at the name
;; Out: BX = the text after the name, AccumulatorLow = the value or the descriptor's address, ValueType = its type
;; Also: ISVAR (GWBAS)
.proc LoadVariable
    call FindVariable                   ; DX = the variable
    ; Falls into <LoadFoundVariable>.
.endproc

;; Loads the variable at DX into the accumulator.
;;
;; <CreateVariable> compares its return address with this one: a variable that does not exist then gives zero or an
;; empty string, and is not created.
;;
;; In: DX = the address of the variable's value, BX = the text, ValueType = the variable's type
;; Out: AccumulatorLow = the value or the descriptor's address
;; Keeps: BX
;; Also: RETVAR (GWBAS)
.proc LoadFoundVariable
    push bx
    xchg bx, dx
    mov [AccumulatorLow], bx            ; the address of a string's descriptor
    call TestValueType
    je Loaded
    call LoadNumber                     ; a number: copy its value
    Loaded:
    pop bx
    ; Falls into <NotLowercase>.
.endproc

;; Returns AL as it is, for <ConvertToUppercase>. <LoadFoundVariable> ends here too.
.proc NotLowercase
    ret
.endproc

;; Reads the character at BX, and makes a capital of a lowercase letter.
;;
;; In: BX = the address of the character
;; Out: AL = the character
;; Keeps: BX, CX, DX
;; Also: MAKUPL (GWBAS)
.proc ReadUppercase
    mov al, [bx]
    ; Falls into <ConvertToUppercase>.
.endproc

;; Makes a capital of a lowercase letter in AL.
;;
;; In: AL = the character
;; Out: AL = the character
;; Keeps: BX, CX, DX
;; Also: MAKUPS (GWBAS)
.proc ConvertToUppercase
    cmp al, 'a'
    jb NotLowercase
    cmp al, $7B                         ; the character after z
    jae NotLowercase
    and al, $5F
    ; Falls into <UppercaseReturn>.
.endproc

;; Returns from <ConvertToUppercase>. <NextOctalDigit> uses it to get to the error on its stack.
.proc UppercaseReturn
    ret
.endproc

;; Reads a line number, or a hexadecimal or octal constant. Nothing in this ROM uses it.
;;
;; In: AL = the first character, BX = the text at it
;; Out: DX = the number, BX = the text after it
;; Also: CNSGET (GWBAS)
.proc ReadNumberOrRadix
    cmp al, '&'
    je ReadRadixConstant
    jmp ReadLineNumber
.endproc

;; Reads a hexadecimal constant (&H), or an octal one (&O or & alone), into the accumulator as an integer.
;;
;; In: BX = the text, at the &
;; Out: BX = the text after the constant, DX, AccumulatorLow = the value, ValueType = 2
;; Errors: Overflow past &HFFFF, Syntax error for an 8 or 9 in an octal constant
;; Also: OCTCNS (GWBAS)
.proc ReadRadixConstant
    mov dx, 0                           ; the value so far
    call GetNextCharacter
    call ConvertToUppercase
    cmp al, 'O'
    je NextOctalDigit
    cmp al, 'H'
    jne ReadOctalDigits                 ; & alone: this is the first octal digit
    mov ch, 5                           ; four digits, and one more that is too many
    ; Falls into <ReadHexDigit>.
.endproc

;; Reads the digits of a hexadecimal constant.
;;
;; In: BX = the text, just before the digit, DX = the value so far, CH = the number of digits still allowed, plus one
;; Errors: Overflow for a fifth digit, even after zeros
;; Also: LOPHEX (GWBAS)
.proc ReadHexDigit
    inc bx
    mov al, [bx]
    call ConvertToUppercase
    call IsLetter
    xchg bx, dx                         ; BX = the value, DX = the text
    jae ReadHexLetter
    cmp al, $3A                         ; the character after 9
    jae FinishRadixConstant
    sub al, '0'
    jb FinishRadixConstant              ; not a digit: the constant ends
    jmps AddHexDigit
.endproc

;; Takes the digits A to F. Any other letter ends the constant.
;;
;; In: AL = the letter, a capital, BX = the value so far, DX = the text
;; Also: ALPTST (GWBAS)
.proc ReadHexLetter
    cmp al, 'G'
    jae FinishRadixConstant
    sub al, $37                         ; A becomes 10
    ; Falls into <AddHexDigit>.
.endproc

;; Adds a hexadecimal digit to the value.
;;
;; In: AL = the digit, 0 to 15, BX = the value so far, DX = the text, CH = the number of digits still allowed with this
;;     one, plus one
;; Also: NXTHEX (GWBAS)
.proc AddHexDigit
    ; Make room for four bits.
    add bx, bx
    add bx, bx
    add bx, bx
    add bx, bx
    or al, bl
    mov bl, al
    xchg bx, dx
    dec ch
    jne ReadHexDigit
    jmp NumberOverflow
.endproc

;; Reads the digits of an octal constant, from the one at BX.
;;
;; In: BX = the text, at the digit, DX = the value so far
;; Also: LOPOC2 (GWBAS)
.proc ReadOctalDigits
    dec bx
    ; Falls into <NextOctalDigit>.
.endproc

;; Reads the digits of an octal constant, from the one after BX.
;;
;; In: BX = the text, just before the digit, DX = the value so far
;; Errors: Overflow past 65535, Syntax error for an 8 or a 9
;; Also: LOPOCT (GWBAS)
.proc NextOctalDigit
    call GetNextCharacter
    xchg bx, dx                         ; BX = the value, DX = the text
    jae FinishRadixConstant             ; not a digit: the constant ends
    cmp al, '8'
    jb AddDigit
    jmp SyntaxError
    AddDigit:
    ; Make room for three bits. A 1 that falls out returns to the overflow error.
    mov cx, NumberOverflow-ROM_BASE
    push cx
    add bx, bx
    jb UppercaseReturn
    add bx, bx
    jb UppercaseReturn
    add bx, bx
    jb UppercaseReturn
    pop cx                              ; no overflow
    mov ch, 0
    sub al, '0'
    mov cl, al
    add bx, cx
    xchg bx, dx
    jmps NextOctalDigit
.endproc

;; Ends a hexadecimal or octal constant: its value goes to the accumulator as an integer.
;;
;; In: BX = the value, DX = the text after the constant
;; Out: BX = the text, DX, AccumulatorLow = the value, ValueType = 2
;; Also: HOCFIN (GWBAS)
.proc FinishRadixConstant
    call StoreInteger
    xchg bx, dx
    ; Falls into <RadixReturn>.
.endproc

;; Returns from <ReadRadixConstant>, and from <ReadExponentSign> after a minus sign.
.proc RadixReturn
    ret
.endproc

;; Calls a built-in function: evaluates its arguments, then goes to its routine through <FunctionTable>.
;;
;; `LEFT$`, `RIGHT$` and `MID$` get the text pointer in DX, and the byte and the string's descriptor on the stack. The
;; others get their argument in the accumulator, a single for those from `SQR` to `ATN`, and return to <RestoreText>.
;; `RND` without an argument goes to <RandomWithoutArgument>.
;;
;; In: BX = the text, at the $FF before the token
;; Out: BX = the text after the function, AccumulatorLow = the value, ValueType = its type
;; Errors: Syntax error, Type mismatch, and the errors of the function
;; Also: ISFUN (GWBAS)
.proc CallFunction
    inc bx
    mov al, [bx]
    sub al, $81                         ; the number of the function
    cmp al, 7                           ; `RND`?
    jne CallNumberedFunction
    push bx
    call GetNextCharacter
    cmp al, '('
    pop bx
    je RndWithArgument
    jmp RandomWithoutArgument
    RndWithArgument:
    mov al, 7
    ; Falls into <CallNumberedFunction>.
.endproc

;; Calls the function whose number is in AL.
;;
;; In: AL = the number, BX = the text, at the token
;; Out: BX = the text after the function, AccumulatorLow = the value, ValueType = its type
;; Also: NTMRND (GWBAS)
.proc CallNumberedFunction
    mov ch, 0
    rol al, 1
    mov cl, al                          ; CX = its offset in <FunctionTable>
    push cx
    call GetNextCharacter
    mov al, cl
    cmp al, 5                           ; below it are `LEFT$`, `RIGHT$` and `MID$`
    jae CallWithOneArgument
    call EvaluateAfterParenthesis       ; the string
    call CheckCharacter
    .byte ','
    call CheckString
    xchg bx, dx                         ; DX = the text
    mov bx, [AccumulatorLow]

    ; Put the string's descriptor on the stack below the offset.
    pop si
    xchg bx, si
    push si
    push bx
    xchg bx, dx                         ; BX = the text
    call EvaluateByte                   ; DL = the number
    xchg bx, dx                         ; DX = the text, BL = the number

    ; Put the number on the stack, and the offset into BX.
    pop si
    xchg bx, si
    push si
    jmps ThroughTable
.endproc

;; Evaluates the argument of a function, makes it a single if needed, and calls the function.
;;
;; In: BX = the text, at the opening parenthesis, the function's offset on the stack
;; Also: OKNORM (GWBAS)
.proc CallWithOneArgument
    call EvaluateParenthesized
    pop si                              ; BX = the offset, with the text on the stack
    xchg bx, si
    push si
    mov al, bl
    cmp al, $0C                         ; below `SQR`: `SGN`, `INT` and `ABS` take any type
    jb DispatchFunction
    cmp al, $1B                         ; up to `ATN` they take a single
    int $A1                             ; a hook for Disk and Advanced BASIC
    push bx
    jae ArgumentReady
    call CsngFunction
    ArgumentReady:
    pop bx
    ; Falls into <DispatchFunction>.
.endproc

;; Goes to a function that returns to <RestoreText>.
;;
;; In: BX = the function's offset, the text pointer on the stack
;; Also: NOTFRF (GWBAS)
.proc DispatchFunction
    mov dx, RestoreText-ROM_BASE
    push dx
    mov al, 1
    mov [OverflowPrint], al             ; print an overflow message only once
    ; Falls into <ThroughTable>.
.endproc

;; Goes to a function through <FunctionTable>.
;;
;; In: BX = the function's offset
;; Also: FINGO (GWBAS)
.proc ThroughTable
    mov cx, FunctionTable-ROM_BASE
    int $A0                             ; a hook for Disk and Advanced BASIC
    ; Falls into <JumpThroughTable>.
.endproc

;; Goes to a routine through a table of addresses.
;;
;; In: CX = the table, BX = the offset of the entry
;; Also: DISPAT (GWBAS)
.proc JumpThroughTable
    add bx, cx
    cs
    jmp word [bx]
.endproc

;; Reads the sign of a number's exponent.
;;
;; In: AL = the character after the E or D, BX = the text at it, DH = the flag for the sign
;; Out: DH = one less for a minus sign, zero = set for a sign, else BX = one less, to read the character again
;; Also: MINPLS (GWBAS)
.proc ReadExponentSign
    dec dh                              ; take it for a minus sign
    cmp al, TOKEN_MINUS
    je RadixReturn
    cmp al, '-'
    je RadixReturn
    inc dh                              ; it is not one
    cmp al, '+'
    jne CheckPlusToken
    SignDone:
    ret
    CheckPlusToken:
    cmp al, TOKEN_PLUS
    je SignDone

    ; No sign. Step back, and keep zero clear.
    lahf
    dec bx
    sahf
    ret
.endproc

;; Turns the result of a comparison into -1 for true or 0 for false, and goes on with the expression.
;;
;; In: AL = 1 when the left operand is less, 0 when equal, $FF when greater, carry = set when greater and clear
;;     otherwise, the mask of <ReadRelations> on the stack
;; Also: DOCMP (GWBAS)
.proc ApplyRelation
    ; Less, equal and greater become 4, 2 and 1. INC keeps carry, which gives the 1.
    inc al
    adc al, al
    pop cx                              ; CH = the mask
    and al, ch
    add al, $FF                         ; carry = set if one of the relations is true
    sbb al, al                          ; $FF or 0
    call ByteToInteger                  ; -1 or 0
    jmps ResumeOperators
.endproc

;; Evaluates `NOT`: complements its operand as an integer, and goes on with the expression.
;;
;; In: BX = the text, at the token
;; Errors: Type mismatch, Overflow
;; Also: NOTER (GWBAS)
.proc ApplyNot
    mov dh, $5A                         ; below the relations: NOT A=B is NOT (A=B)
    call NextOperand
    call CintFunction                   ; BX = the integer
    not bx
    mov [AccumulatorLow], bx

    ; Drop the return address of <EvaluateOperand>. <ApplyNextOperator> takes the text pointer from <Work2>.
    pop cx
    ; Falls into <ResumeOperators>.
.endproc

;; Goes back to <ApplyNextOperator> with the result of an operator as an operand.
;; Also: RETAPG (GWBAS)
.proc ResumeOperators
    jmp ApplyNextOperator
.endproc

;; Sets the flags for the type of the value in the accumulator.
;;
;; Out: AL = the type less 3, carry = clear only for a double, zero = set for a string, sign = set for an integer
;; Keeps: BX, CX, DX
;; Also: GETYPR (GWBAS)
.proc TestValueType
    mov al, [ValueType]
    cmp al, 8
    dec al                              ; DEC keeps carry
    dec al
    dec al
    ret
.endproc

;; Applies AND, OR, XOR, EQV, IMP, MOD or \ to two integers.
;;
;; In: CH = the precedence, which tells the operator: 40 IMP, 50 EQV, 60 XOR, 70 OR, 80 AND, 122 MOD, 123 \,
;;     AccumulatorLow = the right operand, the left one on the stack
;; Out: AccumulatorLow = the result
;; Errors: Type mismatch, Overflow
;; Also: DANDOR (GWBAS)
.proc ApplyIntegerLogic
    mov al, ch
    push ax
    call CintFunction                   ; BX = the right operand
    pop ax
    pop dx                              ; DX = the left operand
    cmp al, $7A                         ; MOD
    jne CheckDivide
    jmp ModuloIntegers
    CheckDivide:
    cmp al, $7B                         ; \
    jne LogicOperator
    jmp DivideToInteger
    LogicOperator:
    ; The others return to <StoreInteger>, with the result in BX.
    mov cx, StoreInteger-ROM_BASE
    push cx
    cmp al, $46                         ; OR
    jne ApplyAnd
    or bx, dx
    ret
.endproc

;; Applies AND, or goes on to the other operators.
;;
;; In: AL = the precedence, DX, BX = the operands
;; Out: BX = the result
;; Also: NOTOR (GWBAS)
.proc ApplyAnd
    cmp al, $50
    jne ApplyXor
    and bx, dx
    ret
.endproc

;; Applies XOR, or goes on to the other operators.
;;
;; In: AL = the precedence, DX, BX = the operands
;; Out: BX = the result
;; Also: NOTAND (GWBAS)
.proc ApplyXor
    cmp al, $3C
    jne ApplyEqv
    xor bx, dx
    ret
.endproc

;; Applies EQV, or goes on to IMP.
;;
;; In: AL = the precedence, DX, BX = the operands
;; Out: BX = the result
;; Also: NOTXOR (GWBAS)
.proc ApplyEqv
    cmp al, $32
    jne ApplyImp
    xor bx, dx
    not bx
    ret
.endproc

;; Applies IMP: A IMP B is NOT (A AND NOT B).
;;
;; In: DX = the left operand, BX = the right one
;; Out: BX = the result
;; Also: NOTEQV (GWBAS)
.proc ApplyImp
    not bx
    and bx, dx
    not bx
    ret
.endproc

;; Returns BX - DX in the accumulator, as an unsigned number: the bytes between two addresses.
;;
;; In: BX, DX = the numbers
;; Out: AccumulatorLow = the difference, a single
;; Also: GIVDBL (GWBAS)
.proc ReturnDifference
    sub bx, dx
    jmp UnsignedToSingle
.endproc

;; The function `LPOS`: returns the column of the printer, from 1. It ignores its argument.
;;
;; Out: AccumulatorLow = the column, an integer
.proc LposFunction
    mov al, [PrinterColumn]
    jmps ReturnColumn
.endproc

;; The function `POS`: returns the column of the cursor, from 1. It ignores its argument.
;;
;; Out: AccumulatorLow = the column, an integer
.proc PosFunction
    call GetConsoleColumn               ; AL = the column, from 0
    ; Falls into <ReturnColumn>.
.endproc

;; Returns a column as an integer.
;;
;; In: AL = the column, from 0
;; Out: AccumulatorLow = the column, from 1, ValueType = 2
.proc ReturnColumn
    inc al
    ; Falls into <ReturnByte>.
.endproc

;; Returns the byte in AL as an integer in the accumulator.
;;
;; In: AL = the byte
;; Out: BX, AccumulatorLow = the integer, ValueType = 2
;; Keeps: CX, DX
;; Also: SNGFLT (GWBAS)
.proc ReturnByte
    mov bl, al
    xor al, al
    mov bh, al
    jmp StoreInteger
.endproc

;; Calls a machine language routine, for the function `USR`.
;;
;; The routine starts in the segment of `DEF SEG`, at the offset that `DEF USR` has set, and ends with a far return.
;; What it leaves in the accumulator is the value of the function.
;;
;; In: BX = the text, at the token
;; Out: AL = the argument's type, BX = the address of <AccumulatorLow>, which has the argument, DX = the descriptor's
;;     address for a string, all for the routine
;; Errors: Illegal function call for a routine that is not set, but not in version 3
;; Also: USRFN (GWBAS)
.proc UsrFunction
    call FindUserRoutine                ; DX = its entry in <UserRoutines>
    push dx
    call EvaluateParenthesized
    pop si                              ; BX = the entry, with the text on the stack
    xchg bx, si
    push si
    mov dx, [bx]                        ; the offset of the routine
.if VERSION = 3

    ; This version compares the whole word. The longer instruction has replaced the first byte of the jump after it,
    ; so the rest of the jumps and the PUSH CS run as the next two instructions. They move the stack to $0EF4, and the
    ; routine cannot return to BASIC.
    cmp dx, $FFFF
    add bp, cx
    mov sp, $0EF4
.else

    ; $FFFF means that no routine is set, but only the low byte is compared.
    cmp dl, $FF
    jne IsSet
    jmp IllegalFunctionCall
    IsSet:
    ; The routine returns to <PopBxAndReturn>, which restores the text pointer.
    push cs
.endif
    mov bx, PopBxAndReturn-ROM_BASE
    push bx
    push word [DefinedSegment]
    push dx                             ; with the segment, the address for the far return below
    mov al, [ValueType]
    push ax                             ; the type
    cmp al, 3                           ; a string: free its temporary
    jne CallRoutine
    call FreeAccumulatorString
    CallRoutine:
    pop ax
    xchg bx, dx                         ; DX = the string's descriptor
    mov bx, AccumulatorLow
    retf                                ; go to the routine
.endproc

;; Reads the digit after `USR`, and finds its entry in <UserRoutines>. Without a digit it is `USR0`.
;;
;; In: BX = the text, at the token
;; Out: DX = the address of the entry, BX = the text after the digit
;; Also: SCNUSR (GWBAS)
.proc FindUserRoutine
    call GetNextCharacter
    mov cx, 0
    cmp al, $1B                         ; above the token for 9
    jae HaveOffset
    cmp al, SMALL_INTEGER               ; below the one for 0
    jb HaveOffset
    call GetNextCharacter
    mov al, [ConstantLow]               ; the digit
    or al, al                           ; clear carry for RCL
    rcl al, 1                           ; two bytes for each entry
    mov cl, al

    ;; Also: NOARGU (GWBAS)
    HaveOffset:
    xchg bx, dx
    mov bx, UserRoutines
    add bx, cx
    xchg bx, dx
    ret
.endproc

;; Runs `DEF USR`: sets the offset of a machine language routine.
;;
;; In: BX = the text, at the token of `USR`
;; Out: BX = the text after the statement
;; Errors: Syntax error without the equal sign, Overflow
;; Also: DEFUSR (GWBAS)
.proc DefUsrStatement
    call FindUserRoutine                ; DX = the entry
    push dx
    call CheckCharacter
    .byte TOKEN_EQUAL
    call EvaluateAddress                ; DX = the offset
    pop si                              ; BX = the entry, with the text on the stack
    xchg bx, si
    push si
    mov [bx], dx
    pop bx
    ret
.endproc

;; Runs `DEF`: `DEF USR`, `DEF SEG`, or `DEF FN`, which stores the address of the definition as the value of the
;; function.
;;
;; `DEF SEG` without a segment goes back to the segment of BASIC's data.
;;
;; In: BX = the text after `DEF`, AL = its first character
;; Out: BX = the text after the statement
;; Errors: Syntax error, Illegal direct for `DEF FN` in direct mode
;; Also: DEF (GWBAS)
.proc DefStatement
    cmp al, TOKEN_USR
    je DefUsrStatement
    cmp al, TOKEN_FN
    je DefineFunction

    ; The word must be `SEG`, which has no token.
    call CheckCharacter
    .byte 'S'
    call CheckCharacter
    .byte 'E'
    call CheckCharacter
    .byte 'G'
    mov dx, ds                          ; without a segment, the one of BASIC's data
    je SetSegment
    call CheckCharacter
    .byte TOKEN_EQUAL
    call EvaluateAddress                ; DX = the segment
    ;; Also: DEFNC2 (GWBAS)
    SetSegment:
    mov [DefinedSegment], dx
    ret
    ;; Also: DEFNC3 (GWBAS)
    DefineFunction:
    call ReadFunctionName               ; DX = the function's value
    call RejectDirectMode
    xchg bx, dx
    mov [bx], dx                        ; the text after the name
    xchg bx, dx
    mov al, [bx]
    cmp al, '('
    je HasParameters
    jmp DataStatement                   ; skip the formula
    HasParameters:
    call GetNextCharacter
    ; Falls into <CreateParameters>.
.endproc

;; Creates the parameters of a `DEF FN` as variables, then skips the formula.
;;
;; In: BX = the text, at a parameter
;; Out: BX = the text after the statement
;; Also: SCNLIS (GWBAS)
.proc CreateParameters
    call FindVariable
    mov al, [bx]
    cmp al, ')'
    jne NextParameter
    jmp DataStatement
    NextParameter:
    call CheckCharacter
    .byte ','
    jmps CreateParameters
.endproc

;; Evaluates a user function: binds the arguments to its parameters, then evaluates its formula.
;;
;; The value of each argument is converted to the type of its parameter and kept on the stack. Once all are there,
;; <StoreParameters> puts them into <NewParameters>, and <EvaluateDefinition> makes that the active block, in which
;; <FindVariable> looks first.
;;
;; In: BX = the text, at the token `FN`
;; Out: BX = the text after the call, AccumulatorLow = the value, ValueType = the function's type
;; Errors: Undefined user function, Syntax error when the number of arguments is wrong, Type mismatch, Illegal function
;;     call when the parameters take 100 bytes or more
;; Also: FNDOER (GWBAS)
.proc CallUserFunction
    call ReadFunctionName               ; DX = the function's value
    mov al, [ValueType]
    or al, al
    push ax                             ; the function's type
    mov [Work2], bx                     ; the text after the name
    xchg bx, dx
    mov bx, [bx]                        ; BX = the definition, 0 for none
    or bx, bx
    jne IsDefined
    jmp UndefinedFunction
    IsDefined:
    mov al, [bx]
    cmp al, '('
    je HasParameters
    jmp EvaluateDefinition
    HasParameters:
    call GetNextCharacter
    mov [Work3], bx                     ; the first parameter
    xchg bx, dx
    mov bx, [Work2]                     ; the arguments
    call CheckCharacter
    .byte '('
    xor al, al
    push ax                             ; a type of 0 ends the values on the stack
    push bx
    xchg bx, dx                         ; BX = the parameters
    ; Falls into <BindNextArgument>.
.endproc

;; Evaluates the next argument of a function, and pushes its value for the next parameter.
;;
;; In: BX = the text of the definition, at the parameter, the text at the argument on the stack
;; Also: ASGMOR (GWBAS)
.proc BindNextArgument
    mov al, $80                         ; no subscripts
    mov [SubscriptMode], al
    call FindVariable                   ; DX = the parameter
    xchg bx, dx
    pop si                              ; BX = the argument, with the parameter on the stack
    xchg bx, si
    push si
    mov al, [ValueType]
    push ax                             ; the parameter's type
    push dx                             ; the text after the parameter
    call EvaluateExpression             ; the argument
    mov [Work2], bx
    pop bx
    mov [Work3], bx
    pop ax
    call ConvertToType
    mov cl, 4                           ; the stack must have room for four words
    call CheckStackRoom

    ; Push the value: eight bytes, whatever its type.
    mov bx, $FFF8
    add bx, sp
    mov sp, bx
    call StoreNumberAt
    mov al, [ValueType]
    push ax                             ; its type
    mov bx, [Work2]
    mov al, [bx]
    cmp al, ')'
    je StoreParameters                  ; the last argument
    call CheckCharacter
    .byte ','
    push bx
    mov bx, [Work3]
    call CheckCharacter                 ; another parameter must follow too
    .byte ','
    jmps BindNextArgument
.endproc

;; Sets the new length of <NewParameters>, after a parameter has got its value there.
;;
;; In: SP = at the new length
;; Also: POPAS2 (GWBAS)
.proc KeepParameter
    pop ax
    mov [NewParameterLength], al
    ; Falls into <StoreParameters>.
.endproc

;; Moves the values on the stack to <NewParameters>, starting with the last, until a type of 0.
;;
;; In: SP = at the values, each one its type, the value in 8 bytes, and the address of its parameter
;; Also: POPASG (GWBAS)
.proc StoreParameters
    pop ax                              ; the type
    or al, al
    je FinishArguments
    mov [ValueType], al

    ; Load the value from the stack, and drop it.
    mov bx, 0
    add bx, sp
    call LoadNumber
    mov bx, 8
    add bx, sp
    mov sp, bx
    pop dx                              ; DX = the parameter
    mov bl, 3                           ; the size of its type and its first two characters
    ; Falls into <StoreOneParameter>.
.endproc

;; Copies the name of a parameter to the end of <NewParameters>, and assigns it the value in the accumulator.
;;
;; A variable has its type, two characters of its name, the number of further characters, those with bit 7 set, and
;; then its value.
;;
;; In: DX = the address of the parameter's value, BL = 3
;; Errors: Illegal function call when the block would take 100 bytes or more
;; Also: LPSIZL (GWBAS)
.proc StoreOneParameter
    ; Go back over the further characters to their number, which has bit 7 clear.
    inc bl
    dec dx
    mov si, dx
    lodsb
    or al, al
    js StoreOneParameter

    ; Go back to the type.
    dec dx
    dec dx
    dec dx
    mov al, [ValueType]
    add al, bl                          ; the size of the name and the value
    mov ch, al
    mov al, [NewParameterLength]
    mov cl, al                          ; CX = the length so far
    add al, ch
    cmp al, $64
    jb HasRoom
    jmp IllegalFunctionCall
    HasRoom:
    push ax                             ; the new length, for <KeepParameter>
    mov al, bl
    mov ch, 0
    mov bx, NewParameters
    add bx, cx
    mov cl, al
    call CopyUpward                     ; copy the type and the name

    ; <AssignAccumulator> takes one of these words as a text pointer, and returns to the other.
    mov cx, KeepParameter-ROM_BASE
    push cx
    push cx
    jmp AssignAccumulator
.endproc

;; Checks that the parameters end with the arguments, then evaluates the function.
;;
;; In: Work2 = the text at the parenthesis after the last argument, Work3 = the text after the last parameter
;; Errors: Syntax error if there are more parameters
;; Also: FINASG (GWBAS)
.proc FinishArguments
    mov bx, [Work2]
    call GetNextCharacter               ; past the parenthesis
    push bx                             ; the text after the call
    mov bx, [Work3]
    call CheckCharacter
    .byte ')'
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    ; Falls into <EvaluateDefinition>.
.endproc

;; Makes <NewParameters> the active parameters, and evaluates the formula of a user function.
;;
;; The active block goes to the stack first, with its length and the address of the block before it.
;;
;; In: BX = the text of the definition, at the equal sign, DX = the text after the call, or that text on the stack from
;;     <FinishArguments>
;; Errors: Syntax error if something follows the formula, Out of memory, and the errors of <EvaluateExpression>
;; Also: FINVLS (GWBAS)
.proc EvaluateDefinition
    push dx
    mov [Work3], bx

    ; The size of the active block and the two words in front of it.
    mov al, [ParameterLength]
    add al, 4
    push ax
.if VERSION = 3
    shr al, 1                           ; in words
.else
    ror al, 1                           ; in words; an odd size sets bit 7, and asks for 128 words more
.endif
    mov cl, al
    call CheckStackRoom
    pop ax

    ; Make room on the stack.
    mov cl, al
    not al
    inc al
    mov bl, al
    mov bh, $FF
    add bx, sp
    mov sp, bx
    push bx

    ; Copy the block there, and link to it.
    mov dx, PreviousParameters
    call CopyUpward
    pop bx
    mov [PreviousParameters], bx

    ; The new block becomes the active one.
    mov bx, [NewParameterLength]
    mov [ParameterLength], bx
    mov cx, bx
    mov bx, ActiveParameters
    mov dx, NewParameters
    call CopyUpward
    mov bh, al                          ; AL = 0 from <CopyUpward>
    mov bl, al
    mov [NewParameterLength], bx        ; the new block is empty again

    ; One more function is active.
    mov bx, [ActiveFunctions]
    inc bx
    mov [ActiveFunctions], bx
    mov al, bh
    or al, bl
    mov [FunctionsActive], al
    mov bx, [Work3]
    call EvaluateAfterEqual             ; the formula

    ; It must be the end of the statement.
    dec bx
    call GetNextCharacter
    je FormulaEnds
    jmp SyntaxError
    FormulaEnds:
    ; A string of a variable, which may be a parameter, is copied. One in <StringTemporaries> is safe.
    call TestValueType
    jne RestoreParameters
    mov dx, NewDescriptor
    mov bx, [AccumulatorLow]
    cmp bx, dx
    jb RestoreParameters
    call CopyString
    call MakeTemporaryFrom
    ; Falls into <RestoreParameters>.
.endproc

;; Puts the caller's parameters back from the stack, and converts the result to the function's type.
;;
;; In: PreviousParameters = the block on the stack, with the text after the call and the function's type above it,
;;     AccumulatorLow = the result
;; Out: BX = the text after the call
;; Also: NOCPRS (GWBAS)
.proc RestoreParameters
    mov bx, [PreviousParameters]
    mov dh, bh
    mov dl, bl
    inc bx
    inc bx

    ; CX = the length of the parameters, and the two words in front of them.
    mov cl, [bx]
    inc bx
    mov ch, [bx]
    inc cx
    inc cx
    inc cx
    inc cx
    mov bx, PreviousParameters
    call CopyUpward
    xchg bx, dx                         ; drop the block
    mov sp, bx

    ; One function less is active.
    mov bx, [ActiveFunctions]
    dec bx
    mov [ActiveFunctions], bx
    mov al, bh
    or al, bl
    mov [FunctionsActive], al
    pop bx                              ; the text after the call
    pop ax                              ; the function's type
    ; Falls into <ConvertToType>.
.endproc

;; Converts the value in the accumulator to the type in AL, through <TypeConversions>.
;;
;; In: AL = the type
;; Out: AccumulatorLow = the value, ValueType = the type
;; Errors: Type mismatch between a string and a number, Overflow for an integer
;; Keeps: BX
;; Also: DOCNVF (GWBAS)
.proc ConvertToType
    push bx
    and al, 7                           ; 8, a double, becomes 0
    mov bx, TypeConversions-ROM_BASE
    mov cl, al
    mov ch, 0
    add bx, cx                          ; <JumpThroughTable> adds CX again: two bytes for each entry
    call JumpThroughTable
    pop bx
    ret
.endproc

;; Copies a byte from DX to BX, for <CopyUpward>.
;; Also: BCTRAL (GWBAS)
.proc CopyNextByte
    mov si, dx
    lodsb
    mov [bx], al
    inc bx
    inc dx
    dec cx
    ; Falls into <CopyUpward>.
.endproc

;; Copies CX bytes from DX to BX, from the first to the last.
;;
;; In: DX = the source, BX = the destination, CX = the number of bytes
;; Out: DX, BX = the addresses after the last bytes, CX, AL = 0
;; Also: BCTRAN (GWBAS)
.proc CopyUpward
    mov al, ch
    or al, cl
    jne CopyNextByte
    ; Falls into <CopyReturn>.
.endproc

;; Returns from <CopyUpward>, and from <RejectDirectMode> in a program.
.proc CopyReturn
    ret
.endproc

;; Gives an error in direct mode.
;;
;; Errors: Illegal direct
;; Keeps: BX, CX, DX
;; Also: ERRDIR (GWBAS)
.proc RejectDirectMode
    push bx
    mov bx, [CurrentLine]               ; $FFFF in direct mode
    inc bx
    or bx, bx
    pop bx
    jne CopyReturn
    mov dl, ERROR_ILLEGAL_DIRECT
    jmp ReportError
.endproc

;; Checks for `FN`, and finds the variable with the function's name. Bit 7 of the first letter tells it from other
;; variables.
;;
;; In: BX = the text, at the token `FN`
;; Out: DX = the address of the function's value, BX = the text after the name, ValueType = its type
;; Errors: Syntax error without `FN` or a name
;; Also: GETFNM (GWBAS)
.proc ReadFunctionName
    call CheckCharacter
    .byte TOKEN_FN
    mov al, $80                         ; no subscripts
    mov [SubscriptMode], al
    or al, [bx]
    mov cl, al                          ; the first letter, with bit 7 set
    jmp FindNamedVariable
.endproc

;; Runs the statements that start with the token of a function: `MID$`, `PEN` and `STRIG`.
;;
;; In: BX = the text at the token, AL = the token less $81
;; Errors: Syntax error for any other token
.proc RunFunctionStatement
    cmp al, $7E                         ; $FF, which comes before a function's token
    je ReadFunctionToken
    jmp SyntaxError
    ReadFunctionToken:
    inc bx
    mov al, [bx]
    inc bx
    cmp al, FUNCTION_MID
    jne CheckPen
    jmp MidStatement
    CheckPen:
    cmp al, FUNCTION_PEN
    jne CheckStrig
    jmp PenStatement
    CheckStrig:
    cmp al, FUNCTION_STRIG
    jne NotAStatement
    jmp StrigStatement
    NotAStatement:
    jmp SyntaxError
.endproc

;; The function `INP`: reads a byte from a port.
;;
;; In: AccumulatorLow = the port
;; Out: AccumulatorLow = the byte, an integer
;; Errors: Overflow for a port outside -32768 to 65535, Type mismatch
;; Also: FNINP (GWBAS)
.proc InpFunction
    call ConvertToAddress               ; BX = the port
    xchg bx, dx
    in al, dx
    jmp ReturnByte
.endproc

;; Reads the port and the byte after it, for `OUT` and `WAIT`.
;;
;; In: BX = the text, at the port
;; Out: DX = the port, AL = the byte, BX = the text after it, zero = set at the end of the statement
;; Errors: Syntax error without the comma, Illegal function call for a value past 255, Overflow
;; Also: SETIO (GWBAS)
.proc ReadPortAndByte
    call EvaluateAddress                ; DX = the port
    push dx
    call CheckCharacter
    .byte ','
    call EvaluateByte
    pop dx
    ret
.endproc

;; Runs `OUT`: writes a byte to a port.
;;
;; In: BX = the text after `OUT`
;; Out: BX = the text after the statement
;; Errors: those of <ReadPortAndByte>
;; Also: FNOUT (GWBAS)
.proc OutStatement
    call ReadPortAndByte                ; DX = the port, AL = the byte
    out dx, al
    ret
.endproc

;; Runs `WAIT`: reads a port until some bits of it are set.
;;
;; The byte from the port is XORed with the third value, 0 when it is not given, and ANDed with the second. The wait
;; ends when the result is not zero.
;;
;; In: BX = the text after `WAIT`
;; Out: BX = the text after the statement
;; Errors: those of <ReadPortAndByte>
;; Also: FNWAIT (GWBAS)
.proc WaitStatement
    call ReadPortAndByte                ; DX = the port, AL = the AND mask
    push dx
    push ax
    mov dl, 0                           ; the XOR mask

    ; Read the character after the AND mask again.
    dec bx
    call GetNextCharacter
    je WaitForPort
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; DL = the XOR mask
    ; Falls into <WaitForPort>.
.endproc

;; Reads the port of `WAIT` until a masked bit is set, or Ctrl+Break is pressed.
;;
;; In: DL = the XOR mask, BX = the text, the AND mask and the port on the stack
;; Out: BX = the text
;; Also: NOTTHR (GWBAS)
.proc WaitForPort
    pop ax
    mov dh, al                          ; the AND mask
    pop si                              ; BX = the port, with the text on the stack
    xchg bx, si
    push si
    ReadPort:
    mov al, [BreakPressed]
    or al, al
    jne StopWaiting
    xchg bx, dx
    in al, dx
    xchg bx, dx
    xor al, dl
    and al, dh
    je ReadPort
    ;; Also: LOPINX (GWBAS)
    StopWaiting:
    pop bx
    ret
.endproc

;; Gives a syntax error. Nothing jumps here; in GW-BASIC this is the statement `CONSOLE`.
;; Also: CONSOL (GWBAS)
.proc UnusedConsoleStatement
    jmp SyntaxError
.endproc

;; Runs `WIDTH`: sets the width of the screen, or of a device given by name, or of an open file.
;;
;; In: BX = the text after `WIDTH`, AL = its first character
;; Out: BX = the text after the statement
;; Errors: Illegal function call for a screen width other than 40 and 80, Internal error for a disk file, Syntax error,
;;     Bad file number
.proc WidthStatement
    cmp al, '#'
    je WidthOfFile
    call EvaluateExpression
    call TestValueType
    jne WidthOfScreen
    call ParseFileName                  ; DH = the number of the device, $FC to $FF
    mov al, dh
    mov dh, 0
    not al                              ; its index, 0 to 3, and 3, CAS1:, without a device
    or al, al
    jns IsDevice
    jmp IllegalFunctionCall
    IsDevice:
    mov dl, al
    push dx                             ; the index
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; AL = the width
    pop dx

    ; The device's routine takes the width off the stack.
    lahf
    xchg al, ah
    push ax
    xchg al, ah

    ; Call its routine for the width: <CallDeviceByIndex> takes the function's number, the index and the text pointer
    ; off the stack.
    push bx
    push dx
    mov al, dl
    add al, al                          ; two bytes for each entry
    mov dl, al
    mov al, DEVICE_WIDTH
    lahf
    xchg al, ah
    push ax
    xchg al, ah
    jmp CallDeviceByIndex
    WidthOfFile:
    ; `WIDTH #n,` sets the width in the file's control block.
    call GetNextCharacter
    call EvaluateByte
    push ax                             ; the number of the file
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; DL = the width
    pop ax
    push bx
    push dx
    call FindFile
    call GetDeviceIndex                 ; AL = the device's index, negative for a disk file
    or al, al
    jns FileOnDevice
    jmp IllegalFunctionCall
    FileOnDevice:
    inc bx                              ; the width follows the device's number
    pop dx
    mov [bx], dl
    pop bx
    ret
    WidthOfScreen:
    call ConvertToByte                  ; AL, DL = the width
    call SetScreenWidth
    mov [ScreenWidth], al
    ; Falls into <SetLastPrintZone>.
.endproc
