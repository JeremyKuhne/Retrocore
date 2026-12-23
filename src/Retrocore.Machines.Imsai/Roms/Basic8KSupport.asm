; retrocore: style=strict
;; 8K BASIC's smaller routines, its errors and the moving of memory, for Basic8K.asm.

;; Compares a character, for <Restarts::Match>.
;; In: A = the word's character, or 0 at its end, HL = the text, B = how many were the same
;; Also: COMP2 (IMSB8K)
.proc MatchCharacter
    ora a
    jnz Differs

    ;; They match.
    ;; Also: COMP3 (IMSB8K)
    Matches:
    xra a

    ;; Gives the text's character.
    ;; Also: COMP4 (IMSB8K)
    End:
    mov a,m
    pop b
    ret

    ;; Looks for a character that isn't the same. After three that were, the words match.
    ;; Also: COMP5 (IMSB8K)
    Differs:
    cmp m
    jz Same
    mov a,b
    cpi 3
    jnc Matches
    jmp End

    ;; Goes on with the next.
    ;; Also: COMP6 (IMSB8K)
    Same:
    inr b
    inx d
    inx h
    jmp Restarts::Match::NextCharacter
.endproc

;; Checks that a statement ends here, and keeps where the next one of its line starts.
;; In: HL = the text
;; Out: HL = the text after the end
;; Also: EOL (IMSB8K)
.proc EndStatement
    rst SKIP_SPACES
    call CheckEnd
    jnz SyntaxError
    cpi ':'
    jnz KeepNext
    sta HasMoreStatements

    ;; Keeps the address.
    ;; Also: EOL1 (IMSB8K)
    KeepNext:
    inx h
    shld NextStatement
    ret
.endproc

;; Checks for a statement's end: a colon or the line's end.
;; In: A = the character
;; Out: zero = set if it is one, A = the character
;; Keeps: B, C, D, E, H, L
;; Also: TSTEL (IMSB8K)
.proc CheckEnd
    ora a
    rz
    cpi ':'
    ret
.endproc

;; Checks that a statement doesn't end here.
;; In: HL = the text
;; Out: A = the next character that isn't a space, HL = its address
;; Keeps: B, C, D, E
;; Also: NOTEO (IMSB8K)
.proc CheckNotEnd
    rst SKIP_SPACES
    call CheckEnd
    jz SyntaxError
    ret
.endproc

;; Reads a line number.
;; In: HL = the text
;; Out: B, C = the number, or 0 without one, HL = the character that ended it
;; Also: PACK (IMSB8K)
.proc ReadLineNumber
    lxi b,0
    mvi a,LINE_NUMBER_DIGITS
    sta LeavesLineOpen

    ;; Reads a digit. A fifth is an SN error.
    ;; Also: PK1 (IMSB8K)
    NextDigit:
    mov a,m
    call CheckDigit
    rnz
    ani DIGIT_MASK
    mov d,a
    lda LeavesLineOpen
    dcr a
    jm SyntaxError
    sta LeavesLineOpen
    mvi e,4

    ;; Shifts the number by a digit.
    ;; Also: PK3 (IMSB8K)
    ShiftBit:
    mov a,c
    ral
    mov c,a
    mov a,b
    ral
    mov b,a
    dcr e
    jnz ShiftBit
    mov a,c
    ora d
    mov c,a
    inx h
    jmp NextDigit
.endproc

;; Takes bytes out of the expression.
;; In: HL = the address before them, A = how many, B = the bytes from there to the expression's end
;; Also: SQUIS (IMSB8K)
.proc CloseUp
    push h
    mov e,a
    mvi d,0
    dad d
    xchg
    pop h
    cma
    inr a
    add b
    mov b,a

    ;; Moves a byte down.
    ;; Also: SQUI2 (IMSB8K)
    MoveByte:
    inx d
    inx h
    ldax d
    mov m,a
    dcr b
    jnz MoveByte
    shld ExpressionEnd
    ret
.endproc

;; Finds the 0 at a word's end.
;; In: DE = the word
;; Out: A = 0, DE = the 0
;; Keeps: B, C, H, L
;; Also: SKP2Z (IMSB8K)
.proc FindEnd
    ldax d
    ora a
    rz
    inx d
    jmp FindEnd
.endproc

;; Puts <Accumulator> on the stack, below the return address, and its address into the expression.
;; In: HL = the expression's last byte
;; Out: HL = its new last byte
;; Keeps: B, C
;; Also: GTEMP (IMSB8K)
.proc StackNumber
    xchg
    xthl
    push h
    push h
    lxi h,0
    dad sp
    inx h
    inx h
    push b
    push d
    push h
    rst STORE
    pop d
    lhld StackedWords
    inx h
    inx h
    shld StackedWords
    pop h
    pop b
    ; Falls into StoreAddress.
.endproc

;; Puts a number's address into the expression.
;; In: HL = the expression's last byte, DE = the address
;; Out: HL = its new last byte
;; Keeps: A, B, C, D, E
;; Also: SADR (IMSB8K)
.proc StoreAddress
    inx h
    mov m,d
    inx h
    mov m,e
    inx h
    mvi m,NUMBER_CODE
    ret
.endproc

;; Checks for a letter.
;; In: HL = the text
;; Out: A = the character, zero = set for a letter
;; Keeps: B, C, D, E, H, L
;; Also: ALPHA (IMSB8K)
.proc CheckLetter
    mov a,m
    cpi 'A'
    rc
    cpi 'Z'
    jmp CheckLast
.endproc

;; Checks for a digit.
;; In: HL = the text
;; Out: A = the character, zero = set for a digit
;; Keeps: B, C, D, E, H, L
;; Also: NUMER (IMSB8K)
.proc CheckDigit
    mov a,m
    cpi '0'
    rc
    cpi '9'
    ; Falls into CheckLast.
.endproc

;; Ends <CheckLetter> and <CheckDigit>.
;; In: A = the character, with the flags of its comparison with the last one that will do
;; Also: NUMEN (IMSB8K)
.proc CheckLast
    rz
    rnc
    cmp a
    ret
.endproc

;; Finds a variable or an array, and adds it if there is none: a 0, an empty text, or an array of <DEFAULT_ELEMENTS>.
;;
;; For an array this leaves the caller's HL on the stack. While a definition is worked out, its argument's name comes
;; first.
;; In: D, E = the name
;; Out: DE = the value's address, or, for an array, HL = the array, negative = set if it was there already
;; Also: SEARC (IMSB8K)
.proc FindVariable
    push h
    lda IsInDefinition
    ora a
    jnz CheckArgument

    ;; Starts with the first variable.
    ;; Also: SCH0 (IMSB8K)
    Start:
    lhld Variables

    ;; Compares a variable.
    ;; Also: SCH1 (IMSB8K)
    CheckVariable:
    mov a,m
    ora a
    jz Add
    dcx h
    dcx h
    mov b,m
    dcx h
    mov c,m
    rst ADD_NEXT
    .byte VARIABLE_HEADER - 1
    mov a,m
    cmp d
    jnz NextVariable
    dcx h
    mov a,m
    inx h
    cmp e
    jnz NextVariable
    mov a,d
    ora a
    jm HaveArray
    dad b
    inx h
    xchg
    pop h
    ret

    ;; Goes to the next.
    ;; Also: SCH2 (IMSB8K)
    NextVariable:
    dad b
    jmp CheckVariable

    ;; Adds the variable.
    ;; Also: SCH3 (IMSB8K)
    Add:
    mov m,d
    dcx h
    mov m,e
    dcx h
    mov a,d
    ora a
    jm AddArray
    mvi m,$FF
    dcx h
    mov a,e
    ora a
    jm AddText
    mvi m,<-(VARIABLE_HEADER + NUMBER_SIZE)
    mvi b,NUMBER_SIZE
    jmp ClearByte

    ;; Adds a text, whose length takes one byte.
    ;; Also: SCH4 (IMSB8K)
    AddText:
    mvi m,<-(VARIABLE_HEADER + 1)
    mvi b,1

    ;; Clears the value.
    ;; Also: SCH5 (IMSB8K)
    ClearByte:
    dcx h
    mvi m,0
    dcr b
    jnz ClearByte
    dcx h
    mvi m,0
    inx h
    xchg
    pop h
    ret

    ;; Compares the argument of the definition.
    ;; Also: SCH6 (IMSB8K)
    CheckArgument:
    lxi h,FunctionArgument
    mov a,m
    cmp d
    jnz Start
    inx h
    mov a,m
    cmp e
    jnz Start
    inx h
    mov d,m
    inx h
    mov e,m
    pop h
    ret

    ;; Adds an array.
    ;; Also: SCH7 (IMSB8K)
    AddArray:
    push h
    mvi m,>(-(ARRAY_HEADER + DEFAULT_ELEMENTS) & $FFFF)
    dcx h
    mvi m,<(-(ARRAY_HEADER + DEFAULT_ELEMENTS) & $FFFF)
    dcx h
    mvi m,0
    dcx h
    mvi m,DEFAULT_LAST
    dcx h
    mvi m,0
    dcx h
    mvi m,DEFAULT_LAST
    lxi b,DEFAULT_ELEMENTS + 1

    ;; Clears its elements, and ends the variables after it.
    ;; Also: SCH8 (IMSB8K)
    ClearElement:
    dcx h
    mvi m,0
    dcx b
    mov a,b
    ora c
    jnz ClearElement
    pop h
    inx h
    inx h

    ;; Leaves HL on the stack.
    ;; Also: SCH9 (IMSB8K)
    HaveArray:
    pop b
    pop d
    push b
    push d
    ret
.endproc

;; Reads a variable's name. No name is an SN error.
;; In: HL = the text
;; Out: D = the letter, E = the digit or a space, with <ARRAY> and <TEXT> set, HL = the text after it
;; Also: VAR (IMSB8K)
.proc ReadVariable
    rst SKIP_SPACES
    call CheckLetter
    jnz SyntaxError
    mov d,a
    mvi e,' '
    inx h
    rst SKIP_SPACES
    call CheckDigit
    jnz CheckText
    mov e,a
    inx h
    rst SKIP_SPACES

    ;; Looks for a $.
    ;; Also: VAR2 (IMSB8K)
    CheckText:
    cpi '$'
    jnz CheckArray
    mov a,e
    ori TEXT
    mov e,a
    inx h
    ret

    ;; Looks for an open parenthesis.
    ;; Also: VAR3 (IMSB8K)
    CheckArray:
    cpi '('
    rnz
    mov a,d
    ori ARRAY
    mov d,a
    ret
.endproc

;; Shows <RunningLine>'s number, and starts a new line.
;; Also: PRLIN (IMSB8K)
.proc ShowLineNumber
    lxi d,LineNumberText
    lhld RunningLine
    call WriteLineNumber
    xchg
    mvi m,0
    lxi h,LineNumberText
    jmp ShowText
.endproc

; The errors. Each one's text ends in <END_OPEN>. The byte after that is <FATAL>, and the next error's restart as well.

;; A line that isn't there.
;; Also: ULERR (IMSB8K)
NoSuchLine:
    rst SHOW_ERROR
    .byte "UL", END_OPEN

;; A division by 0, or a function's argument that it can't have.
;; Also: ZMERR (IMSB8K)
OutOfRange:
    rst SHOW_ERROR
    .byte "OF", END_OPEN

;; An expression that can't be worked out.
;; Also: STERR (IMSB8K)
ExpressionError:
    rst SHOW_ERROR
    .byte "ST", END_OPEN

;; Something that a statement can't have.
;; Also: SNERR (IMSB8K)
SyntaxError:
    rst SHOW_ERROR
    .byte "SN", END_OPEN

;; A RETURN without a GOSUB.
;; Also: RTERR (IMSB8K)
ReturnError:
    rst SHOW_ERROR
    .byte "RT", END_OPEN

;; A READ without DATA, or an EDIT whose text isn't in the line.
;; Also: DAERR (IMSB8K)
NoData:
    rst SHOW_ERROR
    .byte "DA", END_OPEN

;; A NEXT without a FOR, a FOR without a NEXT, or too many loops.
;; Also: NXERR (IMSB8K)
LoopError:
    rst SHOW_ERROR
    .byte "NX", END_OPEN

;; A text that isn't a number, or that doesn't end.
;; Also: CVERR (IMSB8K)
ConversionError:
    rst SHOW_ERROR
    .byte "CV", END_OPEN

;; A cassette record that was read wrong. 8K BASIC has it too, but no cassette.
;; Also: CKERR (IMSB8K)
ChecksumError:
    rst SHOW_ERROR
    .byte "CK", END_OPEN

;; A number that is too large, or an address that is negative or above 65535. The program goes on. The text and the RET
;; follow the restart.
;; Also: OVERR (IMSB8K)
Overflow:
    rst SHOW_ERROR
    .byte "OV", END_OPEN
    ret

;; A number that is too small. The program goes on.
;; Also: UNERR (IMSB8K)
Underflow:
    rst SHOW_ERROR
    .byte "UN", END_OPEN
    ret

;; Shows the error, for <Restarts::ShowError>.
;; In: HL = the error's text, the stack = B, C, D, E, A with the flags, and the caller's HL
;; Also: ERROR (IMSB8K)
.proc ShowErrorText
    call ShowText
    push h
    lxi h,ErrorText
    call ShowText
    call ShowLineNumber
    pop h
    inx h
    mov a,m
    cpi FATAL
    jz Commands::ReadKeys
    pop b
    pop d
    pop psw
    xthl
    ret
.endproc

;; Copies a number from DE to HL.
;; Keeps: C
;; Also: CPY4D (IMSB8K)
.proc CopyNumber
    mvi b,NUMBER_SIZE
    ; Falls into CopyToHL.
.endproc

;; Copies B bytes from DE to HL.
;; Out: HL = the address after them, DE = the address after what was copied, B = 0
;; Keeps: C
;; Also: COPYD (IMSB8K)
.proc CopyToHL
    ldax d
    mov m,a
    inx h
    inx d
    dcr b
    jnz CopyToHL
    ret
.endproc

;; Copies a number from HL to DE.
;; Keeps: C
;; Also: CPY4H (IMSB8K)
.proc CopyNumberFromHL
    mvi b,NUMBER_SIZE
    ; Falls into CopyFromHL.
.endproc

;; Copies B bytes from HL to DE.
;; Out: HL = the address after what was copied, DE = the address after them, B = 0
;; Keeps: C
;; Also: COPYH (IMSB8K)
.proc CopyFromHL
    xchg
    call CopyToHL
    xchg
    ret
.endproc

;; Clears B bytes.
;; In: HL = the first byte
;; Out: HL = the address after them, B = 0
;; Keeps: A, C, D, E
;; Also: ZEROM (IMSB8K)
.proc Clear
    mvi m,0
    inx h
    dcr b
    jnz Clear
    ret
.endproc

;; Gives <Accumulator> as a byte. For more than 255 it gives the high byte of the two instead.
;; Out: A = the byte
;; Keeps: D, E, H, L
;; Also: FBIN (IMSB8K)
.proc GetByte
    push h
    push d
    call GetAddress
    xra a
    ora d
    jnz End
    mov a,e

    ;; Takes the registers back.
    ;; Also: FBIN1 (IMSB8K)
    End:
    pop d
    pop h
    ret
.endproc

;; Loads a function's next argument.
;; In: Address = the code before the argument's address
;; Out: Accumulator = a number, TextBuffer = a text
;; Also: ARG (IMSB8K)
.proc LoadArgument
    lhld Address
    inx h
    mov d,m
    inx h
    mov e,m
    inx h
    shld Address
    dcx h
    jmp Expressions::LoadValue
.endproc

;; Loads the next argument as a byte.
;; Out: A = the byte
;; Also: ARGNU (IMSB8K)
.proc NextArgument
    call LoadArgument
    jmp GetByte
.endproc

;; Turns a word into a number.
;; In: DE = the word, from 0 to 65535
;; Out: Accumulator = the number
;; Also: BINFL (IMSB8K)
.proc FromWord
    lxi h,Accumulator
    mvi m,FRACTION_BITS
    inx h
    mvi m,0
    inx h
    mov m,d
    inx h
    mov m,e
    jmp Arithmetic::Normalize
.endproc
