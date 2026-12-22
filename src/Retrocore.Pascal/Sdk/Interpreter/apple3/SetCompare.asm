; retrocore: style=strict
;; Set comparisons: <CompareSets>, which <EQU at Pcodes::Equal>, <NEQ at Pcodes::NotEqual>,
;; <LEQ at Pcodes::LessOrEqual> and <GEQ at Pcodes::GreaterOrEqual> run for sets.

;; Compares two sets for <EQU at Pcodes::Equal>, <NEQ at Pcodes::NotEqual>, <LEQ at Pcodes::LessOrEqual> or
;; <GEQ at Pcodes::GreaterOrEqual>, and pushes the boolean in their place.
;;
;; <LEQ at Pcodes::LessOrEqual> tests that the set below, the first operand, is a subset of the set on top; any other
;; comparison but <COMPARISON_EQUAL>, <COMPARISON_NOT_EQUAL> and <COMPARISON_LESS_OR_EQUAL> is
;; <GEQ at Pcodes::GreaterOrEqual>, which tests that it is a superset.
;; In: Comparison = the comparison, Stack = the two sets, each with its length in words on top of its bytes
.proc CompareSets

    ;; The stack pointer once both sets are dropped, which <PopSets> leaves here.
    StackAfter = Result

    ;; The boolean, as a word, before it is pushed.
    Boolean = Result + 4

    ;; The <Stack> index of the set below's first byte, which <PopSets> leaves here.
    BelowStart = Pointer

    ;; The shorter set's length in bytes, which <PopSets> leaves here.
    ShorterLength = Mark

    ; Which comparison?
    lda Comparison
    cmp #COMPARISON_EQUAL
    bne NotEqu
    jmp Equal
    NotEqu:
    cmp #COMPARISON_NOT_EQUAL
    bne NotNeq
    jmp NotEqual
    NotNeq:
    cmp #COMPARISON_LESS_OR_EQUAL
    bne Superset
    beq Subset

    ; EQU: the sets are equal.
    Equal:
    jsr SetsEqual
    jmp Push

    ; NEQ: the sets are not equal.
    NotEqual:
    jsr SetsEqual
    bcs Same
    sec
    bcs NeqDone
    Same:
    clc
    NeqDone:
    jmp Push

    ; LEQ: no byte of the set below has a bit the set on top's lacks, pulling the set on top's bytes as it goes.
    Subset:
    jsr PopSets
    ldx BelowStart
    ldy ShorterLength
    beq SubsetRest
    SubsetByte:
    pla
    eor #$FF
    and Stack,x
    bne False
    inx
    dey
    bne SubsetByte

    ; The set below's bytes past the set on top's must be empty.
    SubsetRest:
    jsr RestOfSecondEmpty
    jmp Push

    ; GEQ: no byte of the set on top has a bit the set below's lacks.
    Superset:
    jsr PopSets
    ldy BelowStart
    tsx
    inx
    lda ShorterLength
    beq SupersetRest
    SupersetByte:
    lda Stack,y
    eor #$FF
    and Stack,x
    bne False
    inx
    iny
    dec ShorterLength
    bne SupersetByte

    ; The set on top's bytes past the set below's must be empty.
    SupersetRest:
    jsr RestOfFirstEmpty
    jmp Push

    False:
    clc

    ;; Drops both sets, and pushes carry as a boolean.
    Push:
    ldx StackAfter
    txs
    ldy #0
    sty Boolean+1
    bcc PushBoolean
    iny
    PushBoolean:
    sty Boolean
    lda Boolean+1
    pha
    lda Boolean
    pha
    jmp Fetch::Skip2
.endproc
