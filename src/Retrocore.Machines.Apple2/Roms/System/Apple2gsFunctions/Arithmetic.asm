; retrocore: style=strict
;; The Monitor's arithmetic, $A5D4-$A683: the "+", "-", "*" and "_" commands, on 32-bit numbers.
;;
;; The first number's low word is <Address1> and its high word <FirstNumberHigh>; the second one's, <Address2> and
;; <NumberHigh>.

;; Adds the two numbers and prints the sum, for <Calculate>.
;; Entry:
;;   Subtract = subtracts the second number from the first instead, when the carry is set
.proc AddNumbers
    clc

    ;; Subtracts the second number from the first instead, when the carry is set.
    ;; In: carry = set to subtract
    Subtract:
    rep #%00110000
    .a16
    .i16
    lda NumberHigh
    bcc PushHigh
    eor #$FFFF

    ;; Pushes the second number's high word, or its complement.
    PushHigh:
    pha
    lda Address2
    bcc AddLow
    eor #$FFFF

    ;; Adds the low words, then the high ones over the word pushed.
    AddLow:
    adc Address1
    sta Address2
    lda FirstNumberHigh
    adc 1,s
    sta 1,s
    sep #%00110000
    .a8
    .i8
    jsr PrintArrow
    plx
    pla
    jsr PrintHexYX::AX
    lda Address2High
    ldx Address2
    jsr PrintHexYX::AX

    ;; Ends the line, for <Calculate> too.
    EndLine:
.if ROM_VERSION = 3
    jmp EndListLine
.else
    jmp PrintReturnBlank
.endif
.endproc

;; Prints "-> $".
.proc PrintArrow
    lda #MESSAGE_ARROW
    jmp PrintMessage
.endproc

;; The words that <Calculate> leaves on the stack for the Toolbox's result: two longs.
RESULT_WORDS = 4

;; Runs the Monitor's arithmetic commands (function $A1): prints the sum, the difference, the product, or the quotient
;; and the remainder of the two numbers.
;; In: A = the command's character
.proc Calculate
    cmp #'-'
    beq AddNumbers::Subtract
    cmp #'+'
    beq AddNumbers
    cmp #'*'
    beq Multiply
    clc

    ;; The product has the carry set, and the quotient clear.
    Multiply:
    php
    ldx #RESULT_WORDS
    jsr PushZeros::Words
    .a16
    .i16
    lda FirstNumberHigh
    pha
    lda Address1
    pha
    lda NumberHigh
    pha
    lda Address2
    pha
    ldx #TOOL_LONG_MULTIPLY
    bcs CallTool
    ldx #TOOL_LONG_DIVIDE

    ;; Calls the Toolbox, and pulls the eight bytes it leaves: the product, or the quotient and the remainder.
    CallTool:
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    ldx #0

    ;; Pulls a byte.
    PullByte:
    pla
    sta Address1,x
    inx
    cpx #8
    bne PullByte
    plp
    php
    bcs PrintResult
    lda #'R'
    jsr CallCharacterOut

    ;; Prints the product, or the remainder in the last four bytes, the highest first.
    PrintResult:
    jsr PrintArrow
    ldx #7

    ;; Prints a byte.
    NextByte:
    lda Address1,x
    phx
    jsr CallHexByte
    cpx #4
    bne Below
    lda 2,s
    ror a
    bcs Below

    ; The quotient follows the remainder.
    jsr PrintTabBlanks
    lda #'Q'
    jsr CallCharacterOut
    jsr PrintArrow

    ;; Goes to the byte below.
    Below:
    plx
    dex
    bpl NextByte
    plp
    bra AddNumbers::EndLine
.endproc

.if ROM_VERSION = 3
    ; Unused.
    rts

.endif
;; Pushes zeros for a Toolbox function's result, under the return address it leaves.
;; It leaves 16-bit registers.
;; Keeps: Y, carry, overflow
;; Entry:
;;   Words = pushes X words of zeros
.proc PushZeros
    ldx #3

    ;; Pushes X words of zeros, and leaves 16-bit registers.
    ;; In: X = the words
    ;; Keeps: Y, carry, overflow
    Words:
    rep #%00110000
    .a16
    .i16
    pla

    ;; Pushes one.
    PushZero:
    pea 0
    dex
    bne PushZero
    pha
    rts
    .a8
    .i8
.endproc
