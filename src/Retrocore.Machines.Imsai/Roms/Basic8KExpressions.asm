; retrocore: style=strict
;; 8K BASIC's evaluation of expressions, for Basic8K.asm.

;; Expressions of numbers and texts.
;;
;; The expression is put together above the program, after a <START_CODE>, each operator before its two sides: A*B+C is
;; + * A B C. A value and a function take <ENTRY_SIZE> bytes, with the address first and the code last, and the others
;; one byte. The numbers and the texts that are typed, and the results, are kept on the stack.
;;
;; An operator goes before the value before it. If the operator before that one binds as tightly or more so, what there
;; is up to it is worked out first, as if it were in parentheses. So 8/4*2 is 4, and 2^3^2 is 8^2, which it works out as
;; 63.9995. A minus sign before a value binds less tightly than a power, and more than the rest.
;;
;; An argument, a subscript and an expression in parentheses are worked out at the close parenthesis.
.scope Expressions

;; Works out a function that a DEF in the program gives, for <Evaluate>, by working out the DEF's expression with
;; <FunctionArgument> for the DEF's variable.
;;
;; The expression that is open is kept: <ProgramEnd> is moved past it for the new one, and the rest is on the stack.
;; In: HL = the address of the name's second byte in the expression
;; Also: FN (IMSB8K)
.proc CallDefinition
    push b
    push d
    push h
    xchg
    lhld TextAfter
    push h
    xchg
    shld TextAfter
    lhld StackedWords
    push h
    lda OpenParentheses
    mov b,a
    lda IsInDefinition
    mov c,a
    push b
    lda IsSubscript
    push psw
    xra a
    sta IsSubscript
    lhld FunctionArgument
    push h
    lhld FunctionArgument + 2
    push h
    lhld ProgramEnd
    push h
    lhld ExpressionEnd
    push h
    shld ProgramEnd
    mvi a,1
    sta IsInDefinition
    lhld TextAfter
    mov c,m
    dcx h
    mov b,m
    lxi h,Program

    ;; Looks for the DEF, which must be the first word of its line.
    ;; Also: FN2 (IMSB8K)
    FindDefinition:
    mov a,m
    ora a
    jz SyntaxError
    push h
    rst ADD_NEXT
    .byte .sizeof(Line)
    lxi d,DefineWord
    rst MATCH
    jnz NextLine
    push b
    call ReadVariable
    pop b
    mov a,d
    cmp b
    jnz NextLine
    mov a,e
    cmp c
    jz HaveDefinition

    ;; Goes to the next line.
    ;; Also: FN3 (IMSB8K)
    NextLine:
    pop h
    mov e,m
    mvi d,0
    dad d
    jmp FindDefinition

    ;; Takes the variable's name and the argument's address, works the expression out, and goes back to the one that was
    ;; open.
    ;; Also: FN4 (IMSB8K)
    HaveDefinition:
    pop d
    rst SKIP_SPACES
    cpi '('
    jnz SyntaxError
    inx h
    call ReadVariable
    push h
    lxi h,FunctionArgument
    mov m,d
    inx h
    mov m,e
    inx h
    xchg
    lhld TextAfter
    inx h
    inx h
    mov a,m
    stax d
    inx d
    inx h
    mov a,m
    stax d
    pop h
    rst SKIP_SPACES
    cpi ')'
    jnz SyntaxError
    inx h
    rst SKIP_SPACES
    cpi '='
    jnz SyntaxError
    inx h
    call Evaluate
    call EndStatement
    pop h
    shld ExpressionEnd
    pop h
    shld ProgramEnd
    pop h
    shld FunctionArgument + 2
    pop h
    shld FunctionArgument
    pop psw
    sta IsSubscript
    pop b
    mov a,c
    sta IsInDefinition
    mov a,b
    sta OpenParentheses
    pop h
    shld StackedWords
    pop h
    shld TextAfter
    pop h
    pop d
    dcx h
    shld FunctionAddress
    rst ADD_NEXT
    .byte 5
    shld Address
    jmp WorkOutAll::PushResult
.endproc

;; Works out an expression, which ends at the first character that can't be in it.
;; In: HL = the text
;; Out: Accumulator = a number, TextBuffer = a text, ValueKind = <NUMBER_CODE> or <TEXT_CODE>, HL = the character that
;; ended it
;; Also: EXPR (IMSB8K)
.proc Evaluate
    xra a
    sta OpenParentheses
    xchg
    lxi h,0
    shld StackedWords
    lhld ProgramEnd
    inx h
    mvi m,0
    shld ExpressionEnd
    xchg

    ;; Takes a value, a function, a sign or an open parenthesis.
    ;; Also: LOOKD (IMSB8K)
    NextTerm:
    rst SKIP_SPACES
    call CheckDigit
    jnz NotDigit

    ;; Reads a number.
    ;; Also: LDNUM (IMSB8K)
    ReadNumber:
    call Conversion::Read

    ;; Puts the number on the stack.
    ;; Also: LDF (IMSB8K)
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
    ;; Also: LDALP (IMSB8K)
    NotDigit:
    cpi '.'
    jz ReadNumber
    call CheckLetter
    jnz CheckSign
    mov b,m
    inx h
    mvi c,' '
    call CheckDigit
    jnz CheckFunction
    inx h
    mov c,a

    ;; Looks for a $ after a variable's name, which is in B and C.
    ;; Also: LDV1 (IMSB8K)
    CheckText:
    rst SKIP_SPACES
    cpi '$'
    push psw
    jnz TakeVariable
    mov a,c
    ori TEXT
    mov c,a
    inx h
    rst SKIP_SPACES

    ;; Finds the variable.
    ;; Also: LDV2 (IMSB8K)
    TakeVariable:
    cpi '('
    jz TakeElement
    push h
    mov d,b
    mov e,c
    call FindVariable

    ;; Puts the address of the value into the expression.
    ;; Also: LDV (IMSB8K)
    AddVariable:
    lhld ExpressionEnd
    call StoreAddress
    shld ExpressionEnd
    xchg
    pop h
    pop psw
    jnz NextOperator
    xchg
    mvi m,TEXT_CODE
    xchg
    jmp NextOperator

    ;; Looks for a function if another letter follows.
    ;; Also: LDFN (IMSB8K)
    CheckFunction:
    call CheckLetter
    jnz CheckText

    ;; Goes back to the first letter. Then it looks for RND, for FN and for PI, which come before the other functions.
    ;; Also: LDFN1 (IMSB8K)
    GoBack:
    dcx h
    mov a,m
    cpi ' '
    jz GoBack
    push h
    lxi d,RandomWord
    rst MATCH
    jz TakeRandom
    pop h
    push h
    lxi d,DefinitionWord
    rst MATCH
    jz TakeDefinition
    pop h
    push h
    lxi d,PiWord
    rst MATCH
    jz TakePi

    ;; Looks for a function's name, which needs an open parenthesis.
    ;; Also: FUNC0 (IMSB8K)
    FindFunction:
    pop h
    lxi d,FunctionTable
    push h
    call FindWord
    jz NoFunction
    ldax d
    mov c,a
    inx d
    ldax d
    mov b,a
    rst SKIP_SPACES
    cpi '('
    jnz SyntaxError
    inx d
    ldax d
    jmp TakeFunction

    ;; None: it is a variable of one letter, and what follows ends the expression.
    ;; Also: FUNC4 (IMSB8K)
    NoFunction:
    pop h
    mov b,m
    mvi c,' '
    inx h
    jmp CheckText

    ;; Puts the name of a function that a DEF gives into the expression.
    ;; Also: FNL (IMSB8K)
    TakeDefinition:
    pop d
    call ReadVariable
    mov b,d
    mov c,e
    xchg
    lhld ExpressionEnd
    inx h
    mov m,b
    inx h
    mov m,c
    inx h
    mvi m,NUMBER_DEFINITION
    mov a,c
    ora a
    jp CheckParenthesis
    mvi m,TEXT_DEFINITION

    ;; It needs an open parenthesis.
    ;; Also: FNL3 (IMSB8K)
    CheckParenthesis:
    shld ExpressionEnd
    xchg
    rst SKIP_SPACES
    cpi '('
    jnz SyntaxError
    jmp NextTerm

    ;; Takes RND without an argument as a number below 1.
    ;; Also: LDRND (IMSB8K)
    TakeRandom:
    cpi '('
    jz FindFunction
    push h
    lxi h,Constants::One
    rst LOAD
    call Functions::Random
    pop h
    pop d
    jmp PushNumber

    ;; Takes PI.
    ;; Also: LDPI (IMSB8K)
    TakePi:
    inr a
    pop d
    push psw
    push h
    lxi d,Constants::Pi
    jmp AddVariable

    ;; Puts the function into the expression. A is its code, and BC its routine.
    ;; Also: LDFNC (IMSB8K)
    TakeFunction:
    pop d
    xchg
    lhld ExpressionEnd
    inx h
    mov m,b
    inx h
    mov m,c
    inx h
    mov m,a
    shld ExpressionEnd
    xchg
    jmp NextTerm

    ;; Looks for a minus sign.
    ;; Also: LDDTN (IMSB8K)
    CheckSign:
    cpi '-'
    jnz CheckOther
    xchg
    lhld ExpressionEnd
    inx h
    mvi m,NEGATE_CODE
    shld ExpressionEnd
    xchg

    ;; Goes on after the character.
    ;; Also: SKPP (IMSB8K)
    SkipCharacter:
    inx h
    jmp NextTerm

    ;; Passes over a plus sign, and looks for an open parenthesis and a quote.
    ;; Also: LDDTP (IMSB8K)
    CheckOther:
    cpi '+'
    jz SkipCharacter
    cpi '('
    jz OpenParenthesis
    cpi SINGLE_QUOTE
    jz ReadText
    cpi '"'
    jnz SyntaxError

    ;; Reads a text up to the other quote. It is kept on the stack.
    ;; Also: LITST (IMSB8K)
    ReadText:
    mov c,a
    lxi d,TextBuffer
    mvi b,$FF

    ;; Copies a character.
    ;; Also: LIT1 (IMSB8K)
    CopyCharacter:
    inx h
    mov a,m
    inx d
    stax d
    ora a
    jz SyntaxError
    inr b
    cmp c
    jnz CopyCharacter
    inx h
    lxi d,TextBuffer
    mov a,b
    stax d
    rar
    inr a
    mov c,a
    mvi b,0
    push h
    lhld StackedWords
    dad b
    shld StackedWords
    pop d
    lxi h,0

    ;; Makes room on the stack.
    ;; Also: LIT2 (IMSB8K)
    PushWord:
    push h
    dcr c
    jnz PushWord
    dad sp
    push d
    xchg
    lhld ExpressionEnd
    inx h
    mov m,d
    inx h
    mov m,e
    inx h
    mvi m,TEXT_CODE
    shld ExpressionEnd
    xchg
    lxi d,TextBuffer
    ldax d
    inr a
    mov b,a

    ;; Copies the text there.
    ;; Also: LIT3 (IMSB8K)
    CopyByte:
    ldax d
    mov m,a
    inx h
    inx d
    dcr b
    jnz CopyByte
    pop h
    jmp NextOperator

    ;; Puts an open parenthesis into the expression.
    ;; Also: CERCE (IMSB8K)
    OpenParenthesis:
    xchg
    lxi h,OpenParentheses
    inr m
    lhld ExpressionEnd
    inx h
    mvi m,PARENTHESIS_CODE
    shld ExpressionEnd
    xchg
    jmp SkipCharacter

    ;; Takes an operator, a comma or a close parenthesis. Anything else ends the expression.
    ;; Also: LOOKO (IMSB8K)
    NextOperator:
    rst SKIP_SPACES
    cpi '+'
    mvi b,ADD_CODE
    jz AddOperator
    cpi '-'
    mvi b,SUBTRACT_CODE
    jz AddOperator
    cpi '/'
    mvi b,DIVIDE_CODE
    jz AddOperator
    cpi '^'
    mvi b,POWER_CODE
    jz AddOperator
    cpi ')'
    jz CloseParenthesis
    cpi ','
    jz Comma
    cpi '*'
    mvi b,MULTIPLY_CODE
    jz AddOperator

    ;; Ends the expression, if no parenthesis is open.
    ;; Also: ENDXP (IMSB8K)
    End:
    lda OpenParentheses
    ora a
    jnz SyntaxError
    shld TextAfter
    jmp WorkOutAll

    ;; Looks for where the operator in B goes, from the end.
    ;; Also: OP1 (IMSB8K)
    AddOperator:
    push h
    lxi d,(1 << 8) | PARENTHESIS_CODE
    lhld ExpressionEnd
    mov a,b
    ani KIND_MASK
    mov c,a

    ;; Passes over a value, and stops at an operator, a function, a parenthesis, a comma or the start.
    ;;
    ;; The start's code counts no bytes, for which this goes back 256 bytes. That does no harm, as the operator goes
    ;; before the last value then, which is looked up anew.
    ;; Also: OPLP1 (IMSB8K)
    CheckEntry:
    mov a,m
    push psw
    ani SIZE_MASK

    ;; Passes over a byte of the entry.
    ;; Also: OPLP2 (IMSB8K)
    SkipByte:
    inr d
    dcx h
    dcr a
    jnz SkipByte
    pop psw
    ani KIND_MASK
    cpi NUMBER_CODE
    jz CheckEntry
    cmp c
    jnc Insert
    lhld ExpressionEnd
    rst ADD_NEXT
    .byte <-ENTRY_SIZE
    mvi d,ENTRY_SIZE + 1
    mov e,b

    ;; Puts the code in E before the last value, or a <PARENTHESIS_CODE> before what binds as tightly or more so.
    ;; Also: INS (IMSB8K)
    Insert:
    mov b,e

    ;; Moves the next byte up. After a <PARENTHESIS_CODE> what is in it is worked out, and the operator looked at again.
    ;; Also: INS1 (IMSB8K)
    MoveByte:
    inx h
    mov c,m
    mov m,b
    mov b,c
    dcr d
    jnz MoveByte
    shld ExpressionEnd
    pop h
    mov a,e
    cpi PARENTHESIS_CODE
    jnz SkipCharacter
    jmp WorkOut

    ;; Puts a comma into the expression, or ends it if no parenthesis is open.
    ;; Also: OP2 (IMSB8K)
    Comma:
    lda OpenParentheses
    ora a
    jz End
    xchg
    lhld ExpressionEnd
    inx h
    mvi m,COMMA_CODE
    shld ExpressionEnd
    xchg
    jmp SkipCharacter

    ;; Takes the parenthesis off the open ones.
    ;; Also: OP3 (IMSB8K)
    CloseParenthesis:
    lda OpenParentheses
    dcr a
    sta OpenParentheses
    jm SyntaxError
    inx h

    ;; Works out what there is, back to the last open parenthesis.
    ;; Also: OP4 (IMSB8K)
    WorkOut:
    shld TextAfter
    ; Falls into WorkOutAll.
.endproc

;; Works out the expression from its end, until an open parenthesis or the start is before a value.
;; Also: EVAL (IMSB8K)
.proc WorkOutAll
    lhld ExpressionEnd
    lxi b,0

    ;; Looks at a code. B counts the bytes, and C the values.
    ;; Also: EV1 (IMSB8K)
    CheckCode:
    inr b
    mov a,m
    dcx h
    cpi NUMBER_CODE
    jnz CheckFunction

    ;; Passes over a value.
    ;; Also: EV1A (IMSB8K)
    SkipValue:
    dcx h
    dcx h
    inr b
    inr b
    inr c
    jmp CheckCode

    ;; Looks for a function.
    ;; Also: EV2 (IMSB8K)
    CheckFunction:
    cpi NUMBER_DEFINITION
    jz CallDefinition
    cpi TEXT_DEFINITION
    jz CallDefinition
    push psw
    ani KIND_MASK
    cpi NUMBER_FUNCTION
    jz CallFunction
    cpi TEXT_FUNCTION
    jz CallFunction
    pop psw
    cpi TEXT_CODE
    jz SkipValue
    jmp OpenParenthesis

    ;; Calls the function's routine with its first argument.
    ;; Also: EV2A (IMSB8K)
    CallFunction:
    inx h
    shld Address
    pop d
    push b
    dcx h
    mov e,m
    dcx h
    mov d,m
    shld FunctionAddress
    lxi h,PushResult
    push h
    push d
    call LoadArgument
    pop h
    pchl

    ;; Puts a function's value on the stack.
    ;; Also: EV3 (IMSB8K)
    PushResult:
    lhld FunctionAddress
    inx h
    inx h
    mov a,m
    ani PRECEDENCE_MASK
    cpi TEXT_FUNCTION & PRECEDENCE_MASK
    jz PushText
    pop b
    lhld StackedWords
    inx h
    inx h
    shld StackedWords
    lxi h,0
    push h
    push h
    dad sp
    push b
    push h
    rst STORE
    mvi a,NUMBER_CODE

    ;; Puts the value in the last argument's place, and takes the function and the other arguments out of the
    ;; expression.
    ;; Also: EV3A (IMSB8K)
    ReplaceFunction:
    pop d
    lhld Address
    mov m,a
    dcx h
    mov m,e
    dcx h
    mov m,d
    lhld FunctionAddress
    inx h
    inx h
    mov a,m
    mov b,m
    rst ADD_NEXT
    .byte <-ENTRY_SIZE
    mov a,b
    pop b
    ani ARGUMENTS_MASK
    rar
    rar
    rar
    mov d,a
    add d
    add d
    inr b
    inr b
    call CloseUp
    jmp WorkOutAll

    ;; Puts a text on the stack.
    ;; Also: EV4 (IMSB8K)
    PushText:
    lxi d,TextBuffer
    ldax d
    rar
    inr a
    lhld StackedWords
    mov c,a
    mvi b,0
    dad b
    shld StackedWords
    lxi h,0
    pop b

    ;; Makes room for it.
    ;; Also: EV4A (IMSB8K)
    PushWord:
    push h
    dcr a
    jnz PushWord
    dad sp
    push b
    push h
    ldax d
    inr a
    mov b,a

    ;; Copies it.
    ;; Also: EV4B (IMSB8K)
    CopyByte:
    ldax d
    mov m,a
    inx d
    inx h
    dcr b
    jnz CopyByte
    mvi a,TEXT_CODE
    jmp ReplaceFunction

    ;; Takes an open parenthesis out, and goes on with the text.
    ;; Also: EV5 (IMSB8K)
    OpenParenthesis:
    cpi PARENTHESIS_CODE
    jnz CheckStart
    mvi a,1
    call CloseUp
    lhld TextAfter
    lda IsSubscript
    ora a
    jz Evaluate::NextOperator
    lda OpenParentheses
    ora a
    jnz Evaluate::NextOperator
    jmp WorkOutAll

    ;; At the start, only one value may be left, or two subscripts. It is loaded.
    ;; Also: EV6 (IMSB8K)
    CheckStart:
    ora a
    jnz CheckOperator
    lda IsSubscript
    ora a
    cnz TakeSubscripts
    mov a,c
    cpi 1
    jnz ExpressionError
    inx h
    inx h
    mov d,m
    inx h
    mov e,m
    call LoadValue
    lhld StackedWords

    ;; Takes the values that the expression had off the stack.
    ;; Also: EV7 (IMSB8K)
    PopWord:
    mov a,l
    ora h
    jz End
    pop d
    dcx h
    jmp PopWord

    ;; Gives the subscripts, if this is one.
    ;; Also: DV8 (IMSB8K)
    End:
    lda IsSubscript
    ora a
    cnz GiveSubscripts
    lhld TextAfter
    ret

    ;; Finds the operator's routine.
    ;; Also: EV9 (IMSB8K)
    CheckOperator:
    cpi ADD_CODE
    lxi d,AddOrJoin
    jz CallOperator
    cpi SUBTRACT_CODE
    lxi d,Arithmetic::Subtract
    jz CallOperator
    cpi MULTIPLY_CODE
    lxi d,Arithmetic::Multiply
    jz CallOperator
    cpi DIVIDE_CODE
    lxi d,Arithmetic::Divide
    jz CallOperator
    cpi COMMA_CODE
    jz NegateValue::RemoveCode
    cpi NEGATE_CODE
    jz NegateValue
    cpi POWER_CODE
    lxi d,Power
    jnz ExpressionError

    ;; Loads the first value, and calls the routine with the second one's address in HL. Both must be numbers, or both
    ;; texts.
    ;; Also: EV10 (IMSB8K)
    CallOperator:
    inx h
    inx h
    push b
    push d
    mov d,m
    inx h
    mov e,m
    push h
    call LoadValue
    pop h
    inx h
    inx h
    mov d,m
    inx h
    mov e,m
    inx h
    lda ValueKind
    cmp m
    jnz SyntaxError
    dcx h
    xthl
    lxi b,ReplaceOperation
    push b
    push h
    xchg
    ret
.endproc

;; Adds a number, or joins a text.
;; In: A = the second one's code, HL = its address
;; Also: FADDJ (IMSB8K)
.proc AddOrJoin
    cpi TEXT_CODE
    jz Texts::Join
    jmp Arithmetic::Add
.endproc

;; Works out a power, X^B = EXP(B * LN(X)). A power of 0 is 1, and 0 to any other power is 0. X can't be negative.
;; In: Accumulator = X, HL = the address of B
;; Also: POWER (IMSB8K)
.proc Power
    push h
    lxi h,Term
    rst STORE
    pop h
    rst LOAD
    call TestSign
    jz Functions::Sign::MakeOne
    lxi h,LastNumber
    rst STORE
    lxi h,Term
    rst LOAD
    call TestSign
    rz
    call Functions::NaturalLogarithm
    lxi h,LastNumber
    call Arithmetic::Multiply
    jmp Functions::Exponential
.endproc

;; Multiplies a number by itself. Nothing calls it.
;; Also: XSQR (IMSB8K)
.proc Square
    lxi h,Term
    rst LOAD
    lxi h,Term
    jmp Arithmetic::Multiply
.endproc

;; Puts an operator's result in the place of its second value, and takes out the operator and the first value. The place
;; in the expression and the counts are on the stack.
;; Also: EV11 (IMSB8K)
.proc ReplaceOperation
    pop h
    pop b
    dcx h
    dcx h
    call StackNumber
    rst ADD_NEXT
    .byte <-((2 * ENTRY_SIZE) + 1)
    mvi a,ENTRY_SIZE + 1
    call CloseUp
    jmp WorkOutAll
.endproc

;; Changes a value's sign, for a minus sign before it. A text isn't refused.
;; Also: EVNEG (IMSB8K)
.proc NegateValue
    inx h
    push b
    push h
    inx h
    mov d,m
    inx h
    mov e,m
    call LoadValue
    call Functions::Negate
    pop h
    pop b
    call StackNumber
    rst ADD_NEXT
    .byte <-(ENTRY_SIZE + 1)

    ;; Takes a code of one byte out of the expression: this one, or a comma.
    ;; Also: EVCOM (IMSB8K)
    RemoveCode:
    mvi a,1
    call CloseUp
    lxi h,CommaCount
    inr m
    jmp WorkOutAll
.endproc

;; Loads a value.
;; In: DE = its address, HL = the address of its code in the expression, less 1
;; Out: Accumulator = a number, TextBuffer = a text, ValueKind = its code
;; Also: EVLD (IMSB8K)
.proc LoadValue
    inx h
    mov a,m
    sta ValueKind
    xchg
    cpi TEXT_CODE
    jnz Restarts::Load
    lxi d,TextBuffer
    mov a,m
    inr a
    mov b,a

    ;; Copies a text.
    ;; Also: EVLD1 (IMSB8K)
    CopyByte:
    mov a,m
    stax d
    inx h
    inx d
    dcr b
    jnz CopyByte
    ret
.endproc

;; Takes the second of two subscripts, the column, to <Term>. With one subscript the column is 0.
;; In: C = how many there are
;; Out: C = 1
;; Also: EDM1 (IMSB8K)
.proc TakeSubscripts
    mov a,c
    push h
    cpi 1
    jnz TwoSubscripts
    mvi b,4
    lxi h,Term
    call Clear

    ;; Leaves one value, the first subscript.
    ;; Also: EDM2A (IMSB8K)
    End:
    pop h
    mvi c,1
    ret

    ;; Loads the second one.
    ;; Also: EDM3 (IMSB8K)
    TwoSubscripts:
    cpi 2
    jnz SyntaxError
    rst ADD_NEXT
    .byte 5
    mov d,m
    inx h
    mov e,m
    call LoadValue
    lxi h,Term
    rst STORE
    jmp End
.endproc

;; Gives the subscripts.
;; Out: B, C = the first one, the row, D, E = the second one, the column, or 0
;; Also: EDM4 (IMSB8K)
.proc GiveSubscripts
    call GetAddress
    push d
    pop b
    push b
    lxi h,Term
    rst LOAD
    call GetAddress
    pop b
    xra a
    sta IsSubscript
    ret
.endproc

;; Finds an element of an array, for <Evaluate>, by working out its subscripts as an expression of its own above the one
;; that is open.
;; In: B, C = the array's name, HL = the open parenthesis
;; Also: LDV2A (IMSB8K)
.proc TakeElement
    mov a,b
    ori ARRAY
    mov b,a
    push b
    xchg
    lda OpenParentheses
    push psw
    xra a
    sta OpenParentheses
    lhld StackedWords
    push h
    lxi h,0
    shld StackedWords
    lhld ExpressionEnd
    push h
    inx h
    mvi m,0
    shld ExpressionEnd
    lda IsSubscript
    push psw
    xchg
    mvi a,$FF
    sta IsSubscript
    call Evaluate::NextTerm
    pop psw
    sta IsSubscript
    shld TextAfter
    pop h
    shld ExpressionEnd
    pop h
    shld StackedWords
    pop psw
    sta OpenParentheses
    pop h
    push d
    push b
    xchg
    call FindVariable
    pop d
    pop b
    pop d
    call FindElement
    xchg
    lhld TextAfter
    push h
    jmp Evaluate::AddVariable
.endproc

.endscope
