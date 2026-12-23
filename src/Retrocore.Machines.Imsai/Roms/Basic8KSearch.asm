; retrocore: style=strict
;; 8K BASIC's search for lines and words, and its addresses, for Basic8K.asm.

;; Gives <Accumulator> as an address. A number above 65535, or whose <Functions::Integer> is negative, gives an OV
;; error, which doesn't end the program, and then DE isn't set.
;; Out: DE = the address
;; Also: FACDE (IMSB8K)
.proc GetAddress
    call Functions::Integer
    lda Accumulator
    ora a
    jm Overflow
    sui 16
    jz Load
    jp Overflow
    cma
    inr a
    mov c,a

    ;; Shifts it to the right end.
    ;; Also: FDE1 (IMSB8K)
    ShiftBit:
    xra a
    lxi h,Accumulator + Number::FRACTION
    mvi b,2
    call ShiftRight
    dcr c
    jnz ShiftBit

    ;; Loads the two bytes.
    ;; Also: FDE2 (IMSB8K)
    Load:
    lxi h,Accumulator + Number::FRACTION
    mov d,m
    inx h
    mov e,m
    ret
.endproc

;; Finds a line in the program.
;; In: B, C = its number
;; Out: carry = clear if it is there, HL = the line, or the next one, or the program's end
;; Also: LOCAT (IMSB8K)
.proc FindLine
    lxi h,Program

    ;; Compares a line's number.
    ;; Also: FIND1 (IMSB8K)
    CheckLine:
    mov a,m
    push h
    ora a
    jz NotFound
    inx h
    mov a,m
    cmp b
    jc NextLine
    jnz NotFound
    inx h
    mov a,m
    cmp c
    jc NextLine
    jnz NotFound
    pop h
    ret

    ;; Goes to the next.
    ;; Also: FIND2 (IMSB8K)
    NextLine:
    pop h
    mov e,m
    mvi d,0
    dad d
    jmp CheckLine

    ;; It isn't there.
    ;; Also: FIND3 (IMSB8K)
    NotFound:
    stc
    pop h
    ret
.endproc

;; Finds the word at HL in a table of words, each with a 0, an address and, for a function, its code after it.
;; In: HL = the text, DE = the table
;; Out: zero = clear if it is there, DE = the address after its 0, HL = the text after the word
;; Also: SEEK (IMSB8K), SEEK1 (IMSB8K)
.proc FindWord
    push h
    ldax d
    ora a
    jz End
    rst MATCH
    jnz NextWord
    xthl
    call FindEnd
    inx d
    pop h
    inr a
    ora a
    ret

    ;; Goes to the next word. A function's code has its high bit set.
    ;; Also: SEEK2 (IMSB8K)
    NextWord:
    call FindEnd
    inx d
    inx d
    inx d
    pop h
    ldax d
    ral
    jnc FindWord
    inx d
    jmp FindWord

    ;; It isn't there.
    ;; Also: SEEK3 (IMSB8K)
    End:
    pop h
    ret
.endproc
