; retrocore: style=strict
;; 4K BASIC's copying, its errors, and its reading of names and line numbers, for Basic4K.asm.

;; Clears memory.
;; In: HL = the first byte, B = the bytes
;; Out: HL = the address after them, B = 0
;; Keeps: A, C, D, E
;; Also: ZEROM (IMSB4K)
.proc Clear
    mvi m,0
    inx h
    dcr b
    jnz Clear
    ret
.endproc

;; Copies from HL to DE.
;; In: HL = the first byte, DE = where it goes, B = the bytes
;; Out: HL = the address after them, DE likewise, B = 0
;; Keeps: C
;; Also: COPYH (IMSB4K)
.proc CopyFromHL
    mov a,m
    stax d
    inx h
    inx d
    dcr b
    jnz CopyFromHL
    ret
.endproc

;; Copies from DE to HL.
;; In: DE = the first byte, HL = where it goes, B = the bytes
;; Out: DE = the address after them, HL likewise, B = 0
;; Keeps: C
;; Also: COPYD (IMSB4K)
.proc CopyToHL
    xchg
    call CopyFromHL
    xchg
    ret
.endproc

;; Goes on with <Restarts::Match>: compares a character.
;; In: A = the word's, HL = the text's
;; Also: COMP2 (IMSB4K)
.proc MatchCharacter
    cmp m
    rnz
    inx d
    inx h
    jmp Restarts::Match
.endproc

;; Shows an error.
;; Parameters:
;;   letters = its two letters
.macro Fail letters
    lxi b,(.strat(letters,0) << 8) | .strat(letters,1)
    rst FAIL
.endmacro

;; The errors, each of which is jumped to.
.scope Errors

;; UL: there is no line with the number.
;; Also: ULERR (IMSB4K)
NoSuchLine:
    Fail "UL"

;; OV: a result is too great or too small, a division by 0, or the root of a negative number.
;; Also: OVERR (IMSB4K)
Overflow:
    Fail "OV"

;; ST: an expression that doesn't come out as one number.
;; Also: STERR (IMSB4K)
Stack:
    Fail "ST"

;; SN: something is where it can't be.
;; Also: SNERR (IMSB4K)
Syntax:
    Fail "SN"

;; RT: a RETURN without a GOSUB.
;; Also: RTERR (IMSB4K)
NoGosub:
    Fail "RT"

;; DA: a READ after the last DATA.
;; Also: DAERR (IMSB4K)
OutOfData:
    Fail "DA"

;; FO: more than <MOST_LOOPS> loops.
;; Also: FOERR (IMSB4K)
TooManyLoops:
    Fail "FO"

;; NX: a FOR without its NEXT, or a NEXT without its FOR.
;; Also: NXERR (IMSB4K)
NoNext:
    Fail "NX"

.endscope

;; Reads a line number of up to four digits.
;; In: HL = the text
;; Out: B, C = the number as four decimal digits, or 0 if there is none, HL = the character after it
;; Also: PACK (IMSB4K)
.proc ReadLineNumber
    rst SKIP_SPACES
    lxi b,0
    mvi a,LINE_NUMBER_DIGITS
    sta LeavesLineOpen

    ;; Takes a digit.
    ;; Also: PK1 (IMSB4K)
    NextDigit:
    mov a,m
    call CheckDigitHere
    rnz
    ani DIGIT_MASK
    mov d,a
    lda LeavesLineOpen
    dcr a
    jm Errors::Syntax
    sta LeavesLineOpen
    mvi e,4

    ;; Moves BC a bit to the left.
    ;; Also: PK3 (IMSB4K)
    NextBit:
    mov a,c
    ral
    mov c,a
    mov a,b
    ral
    mov b,a
    dcr e
    jnz NextBit
    mov a,c
    ora d
    mov c,a
    inx h
    jmp NextDigit
.endproc

;; Closes up the expression over bytes that aren't needed any more. The first byte is moved from after DE to after HL.
;; In: DE = the address before the bytes to move, HL = the address before their new place, B = the bytes
;; Out: B = 0
;; Keeps: C
;; Also: SQUIS (IMSB4K), SQUI2 (IMSB4K)
.proc CloseUp
    inx d
    inx h
    ldax d
    mov m,a
    dcr b
    jnz CloseUp
    ret
.endproc

;; Puts <Accumulator> on the stack, under the return address, and its address in the expression.
;; In: HL = the last byte of the expression
;; Out: HL = the new last byte
;; Keeps: B, C
;; Also: GTEMP (IMSB4K)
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
    lda StackedNumbers
    inr a
    sta StackedNumbers
    rst STORE
    pop d
    pop h
    pop b
    ; Falls into StoreAddress.
.endproc

;; Puts the address of a number in the expression.
;; In: HL = the last byte of the expression, DE = the address
;; Out: HL = the new last byte
;; Keeps: A, B, C, D, E
;; Also: SADR (IMSB4K)
.proc StoreAddress
    inx h
    mov m,d
    inx h
    mov m,e
    inx h
    mvi m,NUMBER_CODE
    ret
.endproc

;; Looks for a letter.
;; In: HL = the text
;; Out: zero = set for a letter or a [, A = the first character that isn't a space, HL = its address
;; Keeps: B, C, D, E
;; Also: ALPHA (IMSB4K)
.proc CheckLetter
    rst SKIP_SPACES
    cpi 'A'
    rc
    cpi 'Z' + 1
    rnc
    cmp a
    ret
.endproc

;; Looks for a digit.
;; In: HL = the text
;; Out: zero = set for a digit or a colon, A = the first character that isn't a space, HL = its address
;; Keeps: B, C, D, E
;; Also: NUMER (IMSB4K)
.proc CheckDigit
    rst SKIP_SPACES
    ; Falls into CheckDigitHere.
.endproc

;; Tests a character for a digit.
;; In: A = the character
;; Out: zero = set for a digit or a colon
;; Keeps: A, B, C, D, E, H, L
;; Also: NUMXR (IMSB4K)
.proc CheckDigitHere
    cpi '0'
    rc
    cpi '9' + 1
    rnc
    cmp a
    ret
.endproc

;; Moves the left one of two digits to the right.
;; In: A = the digits
;; Out: A = the left one
;; Keeps: B, C, D, E, H, L
;; Also: RIGHT (IMSB4K)
.proc ShiftRight
    ani LEFT_DIGIT
    rar
    rar
    rar
    rar
    ret
.endproc

;; Finds a variable, or makes it, with the value 0. Nothing checks that there is room.
;; In: D, E = its letter, and its digit or a space
;; Out: DE = the address of its number
;; Keeps: H, L
;; Also: SEARC (IMSB4K)
.proc FindVariable
    push h
    lhld Variables
    lxi b,-VARIABLE_SIZE & $FFFF

    ;; Compares a variable's name.
    ;; Also: SCH1 (IMSB4K)
    NextVariable:
    mov a,m
    ora a
    jz MakeVariable
    cmp d
    jnz SkipVariable
    dcx h
    mov a,m
    inx h
    cmp e
    jnz SkipVariable
    dad b
    inx h
    xchg
    pop h
    ret

    ;; Goes on to the next.
    ;; Also: SCH2 (IMSB4K)
    SkipVariable:
    dad b
    jmp NextVariable

    ;; Puts it after the last.
    ;; Also: SCH3 (IMSB4K)
    MakeVariable:
    mov m,d
    dcx h
    mov m,e
    mvi b,NUMBER_SIZE

    ;; Clears a byte of its number.
    ;; Also: SCH4 (IMSB4K)
    ClearNextByte:
    dcx h
    mvi m,0
    dcr b
    jnz ClearNextByte
    dcx h
    mov m,b
    inx h
    xchg
    pop h
    ret
.endproc

;; Reads a variable's name: a letter, and a digit if there is one.
;; In: HL = the text
;; Out: D, E = the letter, and the digit or a space, A = the character after it, HL = its address
;; Also: VAR (IMSB4K)
.proc ReadVariable
    call CheckLetter
    jnz Errors::Syntax
    mov d,a
    mvi e,' '
    inx h
    call CheckDigit
    rnz
    mov e,a
    inx h
    rst SKIP_SPACES
    ret
.endproc

;; Goes on with <Restarts::Fail>: shows the letters, " ERR @ " and the line's number.
;; In: C = the second letter, HL = its place
;; Also: ERROR (IMSB4K)
.proc ShowError
    mov m,c
    inx h
    mvi m,END_OPEN
    call Terminal::WriteLine
    lxi h,ErrorText
    call Terminal::WriteText
    lxi d,LineBuffer
    lhld RunningLine
    call LineNumbers::Unpack
    xra a
    stax d
    call Terminal::WriteLine
    jmp Commands::ReadCommand
.endproc
