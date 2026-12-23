; retrocore: style=strict
;; The ends of the calls. Each takes the variables, the kept direct page and the parameters away.

;; Goes to a routine whose address is in A and X: it puts the address less one on the stack for the rtl.
;; In: A = the low word of the address, X = its two high bytes
.proc CallPointer
    phx
    phb
    dec a
    sta 1,s
    rtl
.endproc

;; Ends a call without parameters to take away.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithoutWords
    jsr DropVariables
    tya
    cmp #1
    rtl
.endproc

;; Ends a call with a parameter of a word.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithWord
    jsr DropVariables
    lda 5,s
    sta 7,s
    lda 3,s
    sta 5,s
    lda 1,s
    sta 3,s
    pla
    tya
    cmp #1
    rtl
.endproc

;; Ends a call with two words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithTwoWords
    jsr DropVariables
    lda 5,s
    sta 9,s
    lda 3,s
    sta 7,s
    lda 1,s
    sta 5,s
    pla
    pla
    tya
    cmp #1
    rtl
.endproc

;; Ends a call with three words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithThreeWords
    jsr DropVariables
    lda 5,s
    sta 11,s
    lda 3,s
    sta 9,s
    lda 1,s
    sta 7,s
    pla
    pla
    pla
    tya
    cmp #1
    rtl
.endproc

;; Ends a call with four words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithFourWords
    jsr DropVariables
    lda 5,s
    sta 13,s
    lda 3,s
    sta 11,s
    lda 1,s
    sta 9,s
    pla
    pla
    pla
    pla
    tya
    cmp #1
    rtl
.endproc

;; Ends a call with five words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
.proc EndWithFiveWords
    jsr DropVariables
    lda 5,s
    sta 15,s
    lda 3,s
    sta 13,s
    lda 1,s
    sta 11,s
    pla
    pla
    pla
    pla
    pla
    tya
    cmp #1
    rtl
.endproc

;; Ends a definition procedure, with five words of parameters and one return address.
;; In: X = the bytes of the variables
.proc EndDefinition
    jsr DropVariables
    lda 2,s
    sta 12,s
    lda 1,s
    sta 11,s
    pla
    pla
    pla
    pla
    pla
    tya
    cmp #1
    rtl
.endproc

;; Takes the variables away, with the kept direct page after them.
;; In: A = the error, X = the bytes of the variables
;; Out: Y = the error
.proc DropVariables
    tay
    pla
    pld
    cpx #0
    beq Exit

    ;; Takes a word away.
    Next:
    sta 1,s
    pla
    dex
    dex
    bne Next

    ;; Puts the return address back.
    Exit:
    pha
    rts
.endproc

;; Stores the caller's long word in the tool set's direct page, and ends the call.
;; In: A = the direct page, Y = the place
;; Out: A = 0, carry = clear
.proc SetPageLong
    ;; The pointer to the direct page.
    Page = $00

    ;; The long word.
    Value = $0A

    tax
    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    phy
    stx Page
    stz Page + 2
    ply
    lda Value
    sta [Page],y
    iny
    iny
    lda Value + 2
    sta [Page],y
    lda #0
    ldx #4
    jmp EndWithTwoWords
.endproc

;; Puts a word of the tool set's direct page in the caller's result, and ends the call.
;; In: A = the direct page, Y = the place
;; Out: A = 0, carry = clear
.proc GetPageWord
    ;; The pointer to the direct page.
    Page = $00

    ;; The caller's result.
    Result = $0A

    tax
    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    phy
    stx Page
    stz Page + 2
    ply
    lda [Page],y
    sta Result
    lda #0
    ldx #4
    jmp EndWithoutWords
.endproc
