; retrocore: style=strict
;; 4K BASIC's functions, for Basic4K.asm.

;; The functions. Each works on <Accumulator>.
.scope Functions

;; ABS: takes the sign off.
;; Also: ABS (IMSB4K)
.proc Absolute
    lda Accumulator
    ani EXPONENT_MASK
    sta Accumulator
    ret
.endproc

;; SGN: 1, 0 or -1, by the sign.
;; Also: SGN (IMSB4K)
.proc Sign
    call Arithmetic::Test
    rz
    ani NEGATIVE
    push psw
    lxi h,Constants::One
    rst LOAD
    pop psw
    sta Accumulator
    ret
.endproc

;; INT: drops what is after the point, so INT(-1.5) is -1.
;; Also: INT (IMSB4K)
.proc Integer
    lxi h,Accumulator
    mov a,m
    ani EXPONENT_NEGATIVE
    jz AtLeastOne
    mvi b,NUMBER_SIZE
    jmp Clear

    ;; Counts the digits after the point.
    ;; Also: INT2 (IMSB4K)
    AtLeastOne:
    mov a,m
    ani EXPONENT_MASK - EXPONENT_NEGATIVE
    cpi DIGITS - 1
    rp
    mov b,a
    mvi a,DIGITS - 1
    sub b
    mov b,a
    lxi h,Accumulator + NUMBER_SIZE - 1

    ;; Clears a pair, the right one first.
    ;; Also: INT3 (IMSB4K)
    NextPair:
    mov a,m
    ani LEFT_DIGIT
    mov m,a
    dcr b
    rz
    mvi m,0
    dcx h
    dcr b
    jnz NextPair
    ret
.endproc

;; SQR: the square root, by Halley's method: each guess is the last one, times 3 * the number + its square, over 3 *
;; its square + the number. The first is half of the number + 1. It ends at a guess whose square isn't above the
;; number, or that doesn't change.
;; Also: SQR (IMSB4K)
.proc SquareRoot
    call Arithmetic::Test
    jm Errors::Overflow
    rz
    lxi h,RootOf
    rst STORE
    lxi h,Constants::One
    call Arithmetic::Add
    lxi h,Constants::Two
    call Arithmetic::Divide

    ;; Tests a guess.
    ;; Also: SQRLP (IMSB4K)
    NextIteration:
    lxi h,Guess
    rst STORE
    lxi h,Guess
    call Arithmetic::Multiply
    lxi h,GuessSquared
    rst STORE
    lxi h,RootOf
    call Arithmetic::Subtract
    call Arithmetic::Test
    jm TakeGuess
    jz TakeGuess

    ; Works out the next.
    lxi h,GuessSquared
    rst LOAD
    lxi h,Constants::Three
    call Arithmetic::Multiply
    lxi h,RootOf
    call Arithmetic::Add
    lxi h,NextGuess
    rst STORE
    lxi h,Constants::Three
    rst LOAD
    lxi h,RootOf
    call Arithmetic::Multiply
    lxi h,GuessSquared
    call Arithmetic::Add
    lxi h,Guess
    call Arithmetic::Multiply
    lxi h,NextGuess
    call Arithmetic::Divide
    lxi h,NextGuess
    rst STORE
    lxi h,Guess
    call Arithmetic::Subtract
    lxi h,NextGuess
    call Arithmetic::Test
    jz LoadRoot
    rst LOAD
    jmp NextIteration

    ;; Takes the last guess.
    ;; Also: SQRGO (IMSB4K)
    TakeGuess:
    lxi h,Guess

    ;; Loads it.
    ;; Also: SQRGX (IMSB4K)
    LoadRoot:
    rst LOAD
    ret
.endproc

;; Changes the sign, for a minus sign before a number, a variable, a function or a parenthesis.
;; Also: NEG (IMSB4K)
.proc Negate
    call Arithmetic::Test
    rz
    xri NEGATIVE
    sta Accumulator
    ret
.endproc

;; RND: a number from 0 up to 1, from the last one times <RandomFactor>, with the first two pairs of digits exchanged.
;; It has no argument.
;; Also: RND (IMSB4K)
.proc Random
    lxi h,LastRandom
    rst LOAD
    lxi h,RandomFactor
    call Arithmetic::Multiply
    lxi h,Accumulator
    mvi m,<-1 & EXPONENT_MASK
    inx h
    mov b,m
    inx h
    mov c,m
    mov m,b
    dcx h
    mov m,c
    call Arithmetic::Normalize
    lxi h,LastRandom
    rst STORE
    ret
.endproc

.endscope
