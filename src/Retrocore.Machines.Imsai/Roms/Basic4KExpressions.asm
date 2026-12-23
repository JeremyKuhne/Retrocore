; retrocore: style=strict
;; 4K BASIC's evaluation of expressions, for Basic4K.asm.

;; Expressions of numbers, variables, functions, parentheses and the operators +, -, * and /.
;;
;; The expression is put together above the program, each operator before its two sides: A+B*C is + A * B C. A number is
;; three bytes, its address and a <NUMBER_CODE>. The numbers typed and the results are kept on the stack. A close
;; parenthesis, or the end, works out what there is, from the right, which leaves one number.
.scope Expressions

;; Works out an expression, which ends at the first character that can't be in it.
;;
;; * and / go right before the last number, so that they are worked out from the right: 8/4*2 is 8/(4*2), 1.
;;
;; + and - look for the start of the expression, or for the last open parenthesis, a byte at a time, but don't know the
;; bytes of an address from the codes. A number whose address ends in $01, as the 26th variable's does, makes the search
;; pass over what is before it, which can be the start.
;; In: HL = the text
;; Out: Accumulator = the value, HL = the character that ended it
;; Also: EXPR (IMSB4K)
.proc Evaluate
    xra a
    sta OpenParentheses
    sta StackedNumbers
    xchg
    lhld ProgramEnd
    shld ExpressionEnd
    xchg

    ;; Takes a number, a variable, a function, a minus sign or an open parenthesis.
    ;; Also: LOOKD (IMSB4K)
    NextTerm:
    call CheckDigit
    jnz NotDigit

    ;; Reads a number.
    ;; Also: LDNUM (IMSB4K)
    ReadNumber:
    call Conversion::Read

    ;; Puts it on the stack.
    ;; Also: LDF (IMSB4K)
    PushNumber:
    mov b,h
    mov c,l
    lhld ExpressionEnd
    call StackNumber
    shld ExpressionEnd
    mov h,b
    mov l,c
    jmp NextOperator

    ;; Looks for a point or a letter.
    ;; Also: LDALP (IMSB4K)
    NotDigit:
    cpi '.'
    jz ReadNumber
    call CheckLetter
    jnz NotLetter
    mov b,m
    inx h
    mvi c,' '
    call CheckDigit
    jnz OneLetter
    inx h
    mov c,a

    ;; Takes the variable in B and C.
    ;; Also: LDVR1 (IMSB4K)
    TakeVariable:
    push h
    mov d,b
    mov e,c
    call FindVariable
    lhld ExpressionEnd
    call StoreAddress
    shld ExpressionEnd
    pop h
    jmp NextOperator

    ;; Looks for a function's name if another letter follows.
    ;; Also: LDFN (IMSB4K)
    OneLetter:
    call CheckLetter
    jnz TakeVariable

    ;; Goes back to the first letter.
    ;; Also: LDFN1 (IMSB4K)
    GoBack:
    dcx h
    mov a,m
    cpi ' '
    jz GoBack
    push h
    lxi d,Words::Rnd
    rst MATCH
    jz TakeRandom
    pop h
    push h
    lxi d,Words::Sqr
    rst MATCH
    lxi b,Functions::SquareRoot
    jz TakeFunction
    pop h
    push h
    lxi d,Words::Int
    rst MATCH
    lxi b,Functions::Integer
    jz TakeFunction
    pop h
    push h
    lxi d,Words::Abs
    rst MATCH
    lxi b,Functions::Absolute
    jz TakeFunction
    pop h
    push h
    lxi d,Words::Sgn
    rst MATCH
    lxi b,Functions::Sign
    jz TakeFunction

    ; None: it is a variable, and what follows ends the expression.
    pop h
    mov b,m
    mvi c,' '
    inx h
    jmp TakeVariable

    ;; Takes RND as a number.
    ;; Also: LDRND (IMSB4K)
    TakeRandom:
    push h
    call Functions::Random
    pop h
    pop d
    jmp PushNumber

    ;; Takes the function whose routine is in BC. The stack has an address that isn't needed any more.
    ;; Also: LDFNC (IMSB4K)
    TakeFunction:
    pop d
    xchg
    lhld ExpressionEnd
    inx h
    mov m,b
    inx h
    mov m,c
    inx h
    mvi m,FUNCTION_CODE
    shld ExpressionEnd
    xchg
    jmp NextTerm

    ;; Looks for a minus sign.
    ;; Also: LDDTN (IMSB4K)
    NotLetter:
    cpi '-'
    jnz NotMinus
    lxi b,Functions::Negate
    inx h
    push h
    jmp TakeFunction

    ;; Looks for an open parenthesis.
    ;; Also: LDDTP (IMSB4K)
    NotMinus:
    cpi '('
    jnz Errors::Syntax
    lda OpenParentheses
    inr a
    sta OpenParentheses
    xchg
    lhld ExpressionEnd
    inx h
    mvi m,'('
    shld ExpressionEnd
    xchg
    inx h
    jmp NextTerm

    ;; Takes an operator or a close parenthesis, or ends the expression.
    ;; Also: LOOKO (IMSB4K)
    NextOperator:
    rst SKIP_SPACES
    cpi '+'
    jz TakeSum
    cpi '-'
    jz TakeSum
    cpi '*'
    jz TakeProduct
    cpi '/'
    jz TakeProduct
    cpi ')'
    jz CloseParenthesis
    lda OpenParentheses
    ora a
    jnz Errors::Syntax
    shld TextAfter
    jmp WorkOut

    ;; Takes a + or a -.
    ;; Also: OP1 (IMSB4K)
    TakeSum:
    push h
    mov c,m
    mvi b,0
    lhld ExpressionEnd

    ;; Looks at the byte before. B counts the bytes.
    ;; Also: OP1L1 (IMSB4K)
    NextByte:
    inr b
    mov a,m
    cpi '('
    jz Insert
    ora a
    jz Insert

    ; The next jump is never made, as the one above is made for a 0. IMSAI's comment calls the 0 data here, and the
    ; buffer's end above.
    ora a
    jz SkipAddress
    cpi FUNCTION_CODE
    jnz PreviousByte

    ;; Goes past a function's address.
    ;; Also: OP1L2 (IMSB4K)
    SkipAddress:
    dcx h
    dcx h
    inr b
    inr b

    ;; Goes back a byte.
    ;; Also: OP1L3 (IMSB4K)
    PreviousByte:
    dcx h
    jmp NextByte

    ;; Puts the operator in C after HL, and moves the B - 1 bytes after it up.
    ;; Also: INSOP (IMSB4K)
    Insert:
    inx h
    mov a,m
    mov m,c
    mov c,a
    dcr b
    jnz Insert
    shld ExpressionEnd
    pop h
    inx h
    jmp NextTerm

    ;; Takes a * or a /.
    ;; Also: OP2 (IMSB4K)
    TakeProduct:
    push h
    mov c,m
    mvi b,1
    lhld ExpressionEnd

    ;; Goes back past the number, and the functions before it.
    ;; Also: OP2A (IMSB4K)
    GoBackEntry:
    rst ADD_NEXT
    .byte <-ENTRY_SIZE
    inr b
    inr b
    inr b
    mov a,m
    cpi FUNCTION_CODE
    jz GoBackEntry
    jmp Insert

    ;; Takes a close parenthesis.
    ;; Also: OP3 (IMSB4K)
    CloseParenthesis:
    lda OpenParentheses
    dcr a
    sta OpenParentheses
    jm Errors::Syntax
    inx h
    shld TextAfter

    ;; Works out what there is, back to the last open parenthesis or to the start.
    ;; Also: EVAL (IMSB4K)
    WorkOut:
    lhld ExpressionEnd

    ;; Starts counting the bytes in B and the numbers in C.
    ;; Also: EV0 (IMSB4K)
    StartCount:
    lxi b,0

    ;; Looks at the code before.
    ;; Also: EV1 (IMSB4K)
    NextCode:
    inr b
    mov a,m
    dcx h
    cpi NUMBER_CODE
    jnz NotNumber
    dcx h
    dcx h
    inr b
    inr b
    inr c
    jmp NextCode

    ;; Calls a function with the number after it.
    ;; Also: EV2 (IMSB4K)
    NotNumber:
    cpi FUNCTION_CODE
    jnz NotFunction
    inx h
    inx h
    mov d,m
    inx h
    mov e,m
    push b
    push h
    xchg
    rst LOAD
    pop h
    rst ADD_NEXT
    .byte <-ENTRY_SIZE
    mov e,m
    dcx h
    mov d,m
    push h
    lxi h,FunctionDone
    push h
    xchg
    pchl

    ;; Puts the function's value on the stack, and its address in the function's place.
    ;; Also: EV3 (IMSB4K)
    FunctionDone:
    pop d
    pop b
    lxi h,0
    push h
    push h
    lda StackedNumbers
    inr a
    sta StackedNumbers
    dad sp
    push b
    push d
    push h
    rst STORE
    pop d
    pop h
    pop b
    mov m,d
    inx h
    mov m,e
    inx h
    mvi m,NUMBER_CODE

    ; Takes the number out.
    mov d,h
    mov e,l
    dcr b
    inx d
    inx d
    inx d
    call CloseUp
    lhld ExpressionEnd
    rst ADD_NEXT
    .byte <-ENTRY_SIZE
    shld ExpressionEnd
    jmp WorkOut

    ;; Takes out the open parenthesis when one number is left after it, and goes on with the text.
    ;; Also: EV5 (IMSB4K)
    NotFunction:
    cpi '('
    jnz NotParenthesis
    mov a,c
    cpi 1
    jnz Errors::Stack
    mov d,h
    mov e,l
    inx d
    dcr b
    call CloseUp
    lhld ExpressionEnd
    dcx h
    shld ExpressionEnd
    lhld TextAfter
    jmp NextOperator

    ;; Loads the value at the start, and takes the numbers off the stack.
    ;; Also: EV6 (IMSB4K)
    NotParenthesis:
    ora a
    jnz IsOperator
    mov a,c
    cpi 1
    jnz Errors::Stack
    inx h
    inx h
    mov d,m
    inx h
    mov e,m
    xchg
    rst LOAD
    lhld TextAfter
    lda StackedNumbers
    ora a
    rz

    ;; Takes one off.
    ;; Also: EV7 (IMSB4K)
    DropNumber:
    pop d
    pop d
    dcr a
    jnz DropNumber
    ret

    ;; Finds an operator's routine.
    ;; Also: EV9 (IMSB4K)
    IsOperator:
    cpi '+'
    lxi d,CallAdd
    jz Operate
    cpi '-'
    lxi d,CallSubtract
    jz Operate
    cpi '*'
    lxi d,CallMultiply
    jz Operate
    cpi '/'
    lxi d,CallDivide
    jnz Errors::Stack

    ;; Loads the first number, and goes to the routine with the address of the second in DE.
    ;; Also: EV10 (IMSB4K)
    Operate:
    inx h
    inx h
    push b
    push d
    mov d,m
    inx h
    mov e,m
    push h
    xchg
    rst LOAD
    pop h
    inx h
    inx h
    mov d,m
    inx h
    mov e,m
    xthl
    pchl

    ;; Adds.
    ;; Also: FADDJ (IMSB4K)
    CallAdd:
    xchg
    call Arithmetic::Add
    jmp OperatorDone

    ;; Subtracts.
    ;; Also: FSUBJ (IMSB4K)
    CallSubtract:
    xchg
    call Arithmetic::Subtract
    jmp OperatorDone

    ;; Multiplies.
    ;; Also: FMULJ (IMSB4K)
    CallMultiply:
    xchg
    call Arithmetic::Multiply
    jmp OperatorDone

    ;; Divides.
    ;; Also: FDIVJ (IMSB4K)
    CallDivide:
    xchg
    call Arithmetic::Divide

    ;; Puts the result in the operator's place, and takes the rest of its bytes out.
    ;; Also: EV11 (IMSB4K)
    OperatorDone:
    pop h
    pop b
    rst ADD_NEXT
    .byte <(-2 * ENTRY_SIZE)
    call StackNumber
    mov d,h
    mov e,l
    inx d
    inx d
    inx d
    inx d
    mov a,b
    sui ENTRY_SIZE
    mov b,a
    call CloseUp
    lhld ExpressionEnd
    rst ADD_NEXT
    .byte <-(ENTRY_SIZE + 1)
    shld ExpressionEnd
    jmp WorkOut

    ;; The bytes of a number or a function in the expression: an address and a code.
    ENTRY_SIZE = 3
.endproc

.endscope
