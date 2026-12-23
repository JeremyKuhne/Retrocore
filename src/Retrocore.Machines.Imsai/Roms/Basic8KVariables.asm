; retrocore: style=strict
;; 8K BASIC's variables as a statement's targets, and the parts that the arithmetic shares, for Basic8K.asm.

;; Reads a text for INPUT or READ, and stores it. It is in quotes, or goes to a comma or the end without its spaces.
;; In: HL = the text, the stack = the variable's text
;; Out: HL = what ended it, or for quotes the next character that isn't a space
;; Also: GETST (IMSB8K)
.proc ReadTextValue
    lxi d,TextBuffer
    mvi b,0
    mov a,m
    cpi '"'
    jz HaveQuote
    cpi SINGLE_QUOTE
    jz HaveQuote

    ;; Takes a character.
    ;; Also: GETS1 (IMSB8K)
    NextCharacter:
    cpi ','
    jz StoreText
    ora a
    jz StoreText
    inr b
    inx d
    stax d
    inx h
    rst SKIP_SPACES
    jmp NextCharacter

    ;; Keeps the quote.
    ;; Also: GETS2 (IMSB8K)
    HaveQuote:
    mov c,a

    ;; Copies a character. The line's end before the other quote is a CV error.
    ;; Also: GETS3 (IMSB8K)
    CopyCharacter:
    inx h
    mov a,m
    cmp c
    jz SkipQuote
    ora a
    jz ConversionError
    inr b
    inx d
    stax d
    jmp CopyCharacter

    ;; Skips the other quote.
    ;; Also: GETS4 (IMSB8K)
    SkipQuote:
    inx h
    rst SKIP_SPACES

    ;; Stores the text.
    ;; Also: GETS5 (IMSB8K)
    StoreText:
    lxi d,TextBuffer
    mov a,b
    stax d
    pop d
    xchg
    xthl
    push d
    call Statements::SetText
    pop h
    ret
.endproc

;; Finds the variable or the element that a statement gives a value.
;; In: HL = the text with the name
;; Out: B, C = the name, DE = the value's address, HL = the text after it
;; Also: GETS8 (IMSB8K)
.proc FindTarget
    call ReadVariable
    push d
    mov a,d
    ora a
    jp Variable
    call FindVariable
    mvi a,$FF
    sta IsSubscript
    xthl
    call Expressions::Evaluate
    xthl
    call FindElement
    xchg
    pop h
    pop b
    ret

    ;; Finds a variable.
    ;; Also: GETS9 (IMSB8K)
    Variable:
    call FindVariable
    pop b
    ret
.endproc

;; Checks that an exponent is from -63 to 63. If it isn't, it shows an OV or a UN error, and takes the nearest that is.
;; In: A = the exponent
;; Out: A = the exponent
;; Also: FOVUN (IMSB8K)
.proc CheckExponent
    ora a
    jp CheckLarge
    cpi <-63
    rnc
    mvi a,<-63
    jmp Underflow

    ;; Checks a positive one.
    ;; Also: FOV1 (IMSB8K)
    CheckLarge:
    cpi 63 + 1
    rc
    mvi a,63
    jmp Overflow
.endproc

;; Finds an element of an array. A subscript that is too large is an SN error.
;; In: HL = the array, B, C = the row, D, E = the column
;; Out: HL = the element
;; Also: SUBSC (IMSB8K)
.proc FindElement
    push d
    rst ADD_NEXT
    .byte <-VARIABLE_HEADER
    mov d,m
    dcx h
    mov e,m
    mov a,d
    cmp b
    jc SyntaxError
    jnz MultiplyRow
    mov a,e
    cmp c
    jc SyntaxError

    ;; Multiplies the row by the columns of a row.
    ;; Also: SUB1 (IMSB8K)
    MultiplyRow:
    dcx h
    mov d,m
    dcx h
    mov e,m
    xthl
    push h
    push d
    inx d
    lxi h,0

    ;; Adds a row.
    ;; Also: SUB2 (IMSB8K)
    AddRow:
    mov a,b
    ora c
    jz CheckColumn
    dad d
    dcx b
    jmp AddRow

    ;; Checks the column.
    ;; Also: SUB3 (IMSB8K)
    CheckColumn:
    pop d
    pop b
    mov a,d
    cmp b
    jc SyntaxError
    jnz AddColumn
    mov a,e
    cmp c
    jc SyntaxError

    ;; Adds it, and goes down from the first element.
    ;; Also: SUB4 (IMSB8K)
    AddColumn:
    dad b
    dad h
    dad h
    mov a,l
    cma
    adi 1
    mov e,a
    mov a,h
    cma
    aci 0
    mov d,a
    pop h
    dad d
    rst ADD_NEXT
    .byte <-NUMBER_SIZE
    ret
.endproc

;; Tests <Accumulator>.
;; Out: A = its first byte, or 0 for 0, zero = set for 0, negative = set for a negative number
;; Keeps: B, C, D, E, H, L
;; Also: FTEST (IMSB8K)
.proc TestSign
    lda Accumulator + Number::FRACTION
    ora a
    rz
    lda Accumulator
    ori EXPONENT_MASK
    lda Accumulator
    ret
.endproc

;; Makes a number's exponent a signed byte.
;; In: A = the number's first byte
;; Out: A = the exponent, carry = clear
;; Keeps: B, C, D, E, H, L
;; Also: FEXP (IMSB8K)
.proc ExpandExponent
    ani EXPONENT_MASK
    adi EXPONENT_NEGATIVE
    xri EXPONENT_NEGATIVE
    ret
.endproc

;; Subtracts a number of B bytes.
;; In: DE = the last byte of what it is taken from, HL = its own last byte, B = the bytes
;; Out: B = 0, carry = set if it was larger
;; Keeps: C
;; Also: FSUBT (IMSB8K)
.proc SubtractBytes
    xra a

    ;; Goes on with the byte before.
    ;; Also: FSB1 (IMSB8K)
    NextByte:
    ldax d
    sbb m
    stax d
    dcx d
    dcx h
    dcr b
    jnz NextByte
    ret
.endproc

;; Adds a number of three bytes, as <AddBytes>.
;; Also: FADT3 (IMSB8K)
.proc AddThreeBytes
    mvi b,FRACTION_SIZE
    ; Falls into AddBytes.
.endproc

;; Adds a number of B bytes.
;; In: DE = the last byte of what it is added to, HL = its own last byte, B = the bytes
;; Out: B = 0, carry = the carry
;; Keeps: C
;; Also: FADDT (IMSB8K)
.proc AddBytes
    xra a

    ;; Goes on with the byte before.
    ;; Also: FAD1 (IMSB8K)
    NextByte:
    ldax d
    adc m
    stax d
    dcx d
    dcx h
    dcr b
    jnz NextByte
    ret
.endproc

;; Shifts B bytes a bit to the right.
;; In: HL = the first byte, B = the bytes, carry = the bit to shift in
;; Out: HL = the address after them, B = 0, carry = the bit shifted out
;; Keeps: C, D, E
;; Also: FSHFT (IMSB8K)
.proc ShiftRight
    mov a,m
    rar
    mov m,a
    inx h
    dcr b
    jnz ShiftRight
    ret
.endproc
