; retrocore: style=strict
; Closing and opening a gap in the program, the arrays and the variables.

;; Closes a gap: moves the memory from <Pointer1> up to <VariablesEnd> down to <SourceStart>, then adds <MoveDistance>
;; to <VariablesStart>, <ArraysStart> and <VariablesEnd>.
;;
;; The caller sets <MoveDistance> (and <MoveDistanceXByte>) to the distance, negative, in BASIC's three-byte form. The
;; move goes from the bottom up, so the two may overlap. Apple's comment said it adjusts every table pointer and buffer;
;; it adjusts just these three.
;; In: Pointer1 = the first byte to move, SourceStart = where it goes, MoveDistance = <SourceStart> less <Pointer1>
;; Out: SourceStart = unchanged
;; Entry: AdjustPointers = adds <MoveDistance> to the pointers alone, from X = 5 (all three) or 3 (<ArraysStart> and
;;   <VariablesStart>)
;; See: <OpenGap>, <MoveRangeUp>
;; Also: MVDWN (BB13)
.proc CloseGap
    lda SourceStart
    pha
    lda SourceStart+1
    pha
    lda SourceStartXByte
    pha
    ldy #0

    ;; Stops the loop when <Pointer1> reaches <VariablesEnd>.
    ;; Also: MVDWN0 (BB13)
    CheckEnd:
    lda Pointer1
    cmp VariablesEnd
    bne MoveByte
    lda Pointer1+1
    cmp VariablesEnd+1
    bne MoveByte
    lda Pointer1XByte
    cmp VariablesEndXByte
    beq RestoreDestination

    ;; Moves a byte and steps both pointers, keeping their pages in range.
    ;; Also: MVDWN1 (BB13)
    MoveByte:
    lda (Pointer1),Y
    sta (SourceStart),Y
    inc Pointer1
    bne StepDestination
    ldx Pointer1+1
    inx
    cpx #POINTER_PAGE_LIMIT
    bcc StoreSourcePage
    ldx #POINTER_PAGE_FIRST                 ; Into the next bank pair
    inc Pointer1XByte

    ;; Stores <Pointer1>'s page.
    StoreSourcePage:
    stx Pointer1+1

    ;; Steps <SourceStart>.
    ;; Also: MVDWN4 (BB13)
    StepDestination:
    inc SourceStart
    bne CheckEnd
    ldx SourceStart+1
    inx
    cpx #POINTER_PAGE_LIMIT
    bcc StoreDestinationPage
    ldx #POINTER_PAGE_FIRST
    inc SourceStartXByte

    ;; Stores <SourceStart>'s page.
    StoreDestinationPage:
    stx SourceStart+1
    bne CheckEnd                            ; Always

    ;; Gets <SourceStart> back, then adjusts the pointers.
    ;; Also: MVDWN3 (BB13)
    RestoreDestination:
    pla
    sta SourceStartXByte
    pla
    sta SourceStart+1
    pla
    sta SourceStart
    ldx #5                                  ; VariablesEnd, ArraysStart, VariablesStart

    ;; Adds <MoveDistance> to the pointer at <VariablesStart>-1+X, then to those below it.
    ;; Also: MVDWN2 (BB13)
    AdjustPointers:
    clc
    lda VariablesStart-1,X
    adc MoveDistance
    sta VariablesStart-1,X
    lda VariablesStart,X
    adc MoveDistance+1
    ldy VariablesStartXByte-1,X
    jsr Memory::NormalizeAfterAdd
    sta VariablesStart,X
    tya
    adc MoveDistanceXByte
    sta VariablesStartXByte-1,X
    dex
    dex
    bpl AdjustPointers
    rts
.endproc

;; Opens a gap: moves the memory from <SourceStart> up to <VariablesEnd> up by <MoveDistance>, and adds <MoveDistance>
;; to <VariablesEnd>, <ArraysStart> and <VariablesStart>.
;; In: SourceStart = the first byte to move, MoveDistance = the distance, positive
;; Out: SourceStart = unchanged
;; Errors: OUT OF MEMORY when the new top would reach the strings
;; See: <MoveRangeUp>, <CloseGap>
;; Also: MVUP (BB13)
.proc OpenGap
    lda VariablesEnd+1
    sta SourceEnd+1
    lda VariablesEndXByte
    sta SourceEndXByte
    lda VariablesEnd
    sta SourceEnd                           ; The top of what moves
    clc
    adc MoveDistance                        ; and where it goes
    sta DestinationEnd
    lda VariablesEnd+1
    adc MoveDistance+1
    ldy VariablesEndXByte
    jsr Memory::NormalizeAfterAdd
    sta DestinationEnd+1
    tya
    adc MoveDistanceXByte
    sta DestinationEndXByte
    tax
    ldy DestinationEnd+1
    lda DestinationEnd
    jsr MoveRangeUp
    ldx #3                                  ; MoveRangeUp set VariablesEnd: just ArraysStart and VariablesStart
    jmp CloseGap::AdjustPointers
.endproc
