; retrocore: style=strict
;; How an edit record's text, its selection and its caret are drawn.

;; Shows the caret of an active record that has no characters selected, and lets it blink.
.proc ShowCaret
    ldy #EDIT_ACTIVE
    lda [Record],y
    beq Exit
    jsr CompareSelection
    bne Exit
    lda #1
    ldy #EDIT_CARET_BLINKS
    sta [Record],y
    ldy #EDIT_CARET_SHOWS
    lda [Record],y
    bne Exit
    lda #1
    sta [Record],y
    jmp ToggleCaret

    ;; Returns.
    Exit:
    rts
.endproc

;; Takes the caret of an active record off the screen.
.proc HideCaret
    ldy #EDIT_ACTIVE
    lda [Record],y
    beq Exit
    ldy #EDIT_CARET_BLINKS
    lda #0
    sta [Record],y
    ldy #EDIT_CARET_SHOWS
    lda [Record],y
    beq Exit
    lda #0
    sta [Record],y
    jmp ToggleCaret

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws the caret, or takes it away: inverts one column at the selection's start.
.proc ToggleCaret
    ldy #EDIT_START
    lda [Record],y
    sta From
    sta To
    jsr MeasureRange
    inc RangeRight
    ldy #EDIT_CARET_HOOK + 2
    jsr InvertRange
    rts
.endproc

;; Inverts the selection of an active record.
.proc ToggleSelection
    ldy #EDIT_ACTIVE
    lda [Record],y
    bne Start
    rts

    ;; The selection is the range.
    Start:
    ldy #EDIT_START
    lda [Record],y
    sta From
    ldy #EDIT_END
    lda [Record],y
    sta To

    ;; Inverts the characters of the range.
    ToggleRange:
    jsr MeasureRange
    ldy #EDIT_HIGHLIGHT_HOOK + 2
    jsr InvertRange
    rts
.endproc

;; Inverts the rectangle around the range, or has the program's routine do that.
;; In: Y = the place of the high word of the pointer to the program's routine
.proc InvertRange
    pea 0
    tdc
    clc
    adc #RangeTop
    pha
    lda [Record],y
    dey
    dey
    ora [Record],y
    bne CallHook
    ldx #TOOL_INVERT_RECT
    jsl ToolDispatcher
    rts

    ;; The program's routine gets the pointer to the rectangle.
    CallHook:
    jsl FIRMWARE_BANK + JumpToHook
    rts
.endproc

;; Goes to the program's routine whose pointer is in the edit record.
;; In: Y = the place of the pointer's low word
.proc JumpToHook
    sec
    lda [Record],y
    sbc #1
    tax
    iny
    iny
    lda [Record],y
    sbc #0
    sep #%00100000
    .a8
    pha
    rep #%00100000
    .a16
    phx
    rtl
.endproc

;; Draws the text from the range's start on. A text that isn't at the left side is drawn whole.
.proc DrawEditText
    ldy #EDIT_JUSTIFICATION
    lda [Record],y
    beq Erase
    stz From

    ;; Erases the rectangle up to the view's right side.
    Erase:
    lda From
    sta To
    jsr MeasureRange
    ldy #EDIT_VIEW + 6
    lda [Record],y
    sta RangeRight
    pea 0
    tdc
    clc
    adc #RangeTop
    pha
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    ldy #EDIT_JUSTIFICATION
    lda [Record],y
    beq Draw
    jsr JustifyText

    ;; Draws the characters.
    Draw:
    lda RangeLeft
    pha
    lda RangeTop
    clc
    ldy #EDIT_BASE_LINE
    adc [Record],y
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    ldy #EDIT_LENGTH
    lda [Record],y
    sec
    sbc From
    beq Exit
    tay
    clc
    lda TextPointer
    adc From
    tax
    lda TextPointer + 2
    adc #0
    pha
    phx
    phy
    jsl FIRMWARE_BANK + DrawCharacters

    ;; Returns.
    Exit:
    rts
.endproc

;; Moves the sides of the text's rectangle in the edit record, so that the text is in the middle or at the right side.
;;
;; The sides that the program gave are lost, and the rectangle is as wide as the text.
;; In: A = the justification: 1 for the middle, or negative for the right side
.proc JustifyText
    pha
    ldy #EDIT_LENGTH
    lda [Record],y
    tax
    pea 0
    pei (TextPointer + 2)
    pei (TextPointer)
    phx
    jsl FIRMWARE_BANK + MeasureCharacters
    sec
    ldy #EDIT_RECTANGLE + 6
    lda [Record],y
    ldy #EDIT_RECTANGLE + 2
    sbc [Record],y
    cmp 1,s
    bcc Wider
    sbc 1,s
    sta 1,s
    lda 3,s
    bmi MoveIn
    lda 1,s
    lsr a
    sta 1,s

    ;; The text is narrower: the left side goes to the right by the space, or by half of it, and the right side to the
    ;; left by half.
    MoveIn:
    clc
    ldy #EDIT_RECTANGLE + 2
    lda [Record],y
    adc 1,s
    sta [Record],y
    sta RangeLeft
    lda 3,s
    bmi Exit
    sec
    ldy #EDIT_RECTANGLE + 6
    lda [Record],y
    sbc 1,s
    sta [Record],y

    ;; Returns.
    Exit:
    pla
    pla
    rts

    ;; The text is wider: the same in the other direction.
    Wider:
    pha
    sec
    lda 3,s
    sbc 1,s
    sta 3,s
    pla
    lda 3,s
    bmi MoveOut
    lda 1,s
    lsr a
    sta 1,s

    ;; Moves the left side, and the right side for a text in the middle.
    MoveOut:
    sec
    ldy #EDIT_RECTANGLE + 2
    lda [Record],y
    sbc 1,s
    sta [Record],y
    sta RangeLeft
    lda 3,s
    bmi ReturnAfter
    clc
    ldy #EDIT_RECTANGLE + 6
    lda [Record],y
    adc 1,s
    sta [Record],y

    ;; Returns.
    ReturnAfter:
    pla
    pla
    rts
.endproc

;; Draws characters, or as many of the password's character. The caller pushes their pointer and their number as for
;; <Apple2gsToolbox:DrawText>.
.proc DrawCharacters
    ldy #EDIT_PASSWORD
    lda [Record],y
    bne Password
    ldx #TOOL_DRAW_TEXT
    jsl ToolDispatcherFromGlue
    rtl

    ;; Draws a password, from the stack.
    Password:
    tax
    lda 4,s
    sta PasswordLength
    jsr PushPassword
    tsc
    inc a
    pea 0
    pha
    pei (PasswordLength)
    ldx #TOOL_DRAW_TEXT
    jsl ToolDispatcher
    lda PasswordLength
    jsr PullPassword
    lda 1,s
    sta 7,s
    lda 2,s
    sta 8,s
    pla
    pla
    pla
    rtl
.endproc

;; Pushes the password's character.
;; In: A = the number of times, X = the character
.proc PushPassword
    cmp #0
    bne Start
    rts

    ;; There are characters.
    Start:
    tay
    txa
    plx
    sep #%00100000

    ;; The next one.
    PushCharacter:
    .a8
    pha
    dey
    bne PushCharacter
    rep #%00100000
    .a16
    phx
    rts
.endproc

;; Takes away what <PushPassword> pushed.
;; In: A = the number of characters
.proc PullPassword
    cmp #0
    bne Start
    rts

    ;; There are characters.
    Start:
    tay
    txa
    plx
    sep #%00100000

    ;; The next one.
    PullCharacter:
    .a8
    pla
    dey
    bne PullCharacter
    rep #%00100000
    .a16
    phx
    rts
.endproc

;; Measures characters, or as many of the password's character. The caller pushes a word for the width, their pointer
;; and their number as for <Apple2gsToolbox:TextWidth>.
.proc MeasureCharacters
    ;; The width of the stand-ins, once they are measured.
    Width = $60

    ldy #EDIT_PASSWORD
    lda [Record],y
    bne Password
    ldx #TOOL_TEXT_WIDTH
    jsl ToolDispatcherFromGlue
    rtl

    ;; Measures a password, from the stack.
    Password:
    tax
    lda 4,s
    sta PasswordLength
    jsr PushPassword
    tsc
    inc a
    pha
    pea 0
    pha
    pei (PasswordLength)
    ldx #TOOL_TEXT_WIDTH
    jsl ToolDispatcher
    lda PasswordLength
    plx
    stx Width
    jsr PullPassword
    lda Width
    sta 10,s
    lda 1,s
    sta 7,s
    lda 2,s
    sta 8,s
    pla
    pla
    pla
    rtl
.endproc

;; Finds the rectangle around the range of the text, which it puts in order.
;; Out: A = the right side
.proc MeasureRange
    lda From
    cmp To
    bcc Top
    ldx To
    sta To
    stx From

    ;; The top and the bottom.
    Top:
    ldy #EDIT_RECTANGLE
    lda [Record],y
    sta RangeTop
    ldy #EDIT_LINE_HEIGHT
    clc
    adc [Record],y
    sta RangeBottom
    ldy #EDIT_RECTANGLE + 2
    lda [Record],y
    sta RangeLeft
    lda From
    beq Right
    pea 0
    pei (TextPointer + 2)
    pei (TextPointer)
    pei (From)
    jsl FIRMWARE_BANK + MeasureCharacters
    pla
    clc
    adc RangeLeft
    sta RangeLeft

    ;; An empty range has its right side at the left one.
    Right:
    lda To
    cmp From
    bne MeasureEnd
    lda RangeLeft
    bra StoreRight

    ;; The characters up to the range's end.
    MeasureEnd:
    pea 0
    pei (TextPointer + 2)
    pei (TextPointer)
    pei (To)
    jsl FIRMWARE_BANK + MeasureCharacters
    pla
    ldy #EDIT_RECTANGLE + 2
    clc
    adc [Record],y

    ;; The right side.
    StoreRight:
    sta RangeRight
    rts
.endproc

;; Has the range start with the selection.
.proc RangeFromStart
    ldy #EDIT_START
    lda [Record],y
    sta From
    rts
.endproc

;; Loads the pointer to the first selected character.
;; Out: Y = the place of the selection's start in the record
.proc PointToSelection
    clc
    ldy #EDIT_START
    lda [Record],y
    adc TextPointer
    sta Selected
    lda #0
    adc TextPointer + 2
    sta Selected + 2
    rts
.endproc

;; Counts the selected characters.
;; Out: A = their number
.proc CountSelected
    ldy #EDIT_END
    lda [Record],y
    sec
    ldy #EDIT_START
    sbc [Record],y
    rts
.endproc

;; Compares the selection's end with its start.
;; Out: A = the end, Y = the place of the start in the record, zero = set for only a caret, carry = clear for an end
;;   before the start
.proc CompareSelection
    ldy #EDIT_END
    lda [Record],y
    ldy #EDIT_START
    cmp [Record],y
    rts
.endproc

;; Has the selection's start be before its end.
.proc OrderSelection
    jsr CompareSelection
    bcs Exit
    tax
    lda [Record],y
    pha
    txa
    sta [Record],y
    ldy #EDIT_END
    pla
    sta [Record],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the selection's end be at the text's end at most, and its start at the selection's end at most.
.proc LimitSelection
    ldy #EDIT_LENGTH
    lda [Record],y
    ldy #EDIT_END
    cmp [Record],y
    bcs LimitStart
    sta [Record],y

    ;; The start.
    LimitStart:
    lda [Record],y
    ldy #EDIT_START
    cmp [Record],y
    bcs Exit
    sta [Record],y

    ;; Returns.
    Exit:
    rts
.endproc
