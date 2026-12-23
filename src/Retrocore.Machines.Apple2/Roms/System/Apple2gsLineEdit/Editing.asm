; retrocore: style=strict
;; What the calls share to change the text of an edit record and to find a place in it.

;; Deletes the selected characters, and leaves the caret there. It moves the text after them two bytes at a time.
.proc DeleteSelection
    jsr CountSelected
    beq Exit
    sta Number
    ldy #EDIT_LENGTH
    lda [Record],y
    sec
    ldy #EDIT_END
    sbc [Record],y
    beq StoreCaret
    sta OtherNumber
    jsr PointToSelection
    clc
    lda Number
    adc Selected
    sta Pointer
    lda #0
    adc Selected + 2
    sta Pointer + 2
    ldy #0

    ;; The next two bytes of the text after the selection.
    MoveWord:
    lda [Pointer],y
    sta [Selected],y
    iny
    iny
    cpy OtherNumber
    bcc MoveWord

    ;; The selection ends where it starts, and the text is shorter.
    StoreCaret:
    ldy #EDIT_START
    lda [Record],y
    ldy #EDIT_END
    sta [Record],y
    ldy #EDIT_LENGTH
    lda [Record],y
    sec
    sbc Number
    sta [Record],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Puts <SourceLength> characters from <Source> on in place of the selection, and leaves the caret after them. As many
;; as there are selected are stored over them, and the others are deleted or inserted.
.proc ReplaceSelection
    ;; The number of characters that are selected.
    SelectedLength = $00

    ;; How many more characters there are to insert than that. It isn't positive if there are fewer.
    Difference = $02

    jsr CountSelected
    sta SelectedLength
    jsr PointToSelection
    ldx SelectedLength
    sec
    lda SourceLength
    sbc SelectedLength
    bcs StoreOver
    ldx SourceLength

    ;; The number of characters to store over the selected ones, the lower of both.
    StoreOver:
    sta Difference
    txa
    beq Rest
    ldy #EDIT_START
    clc
    adc [Record],y
    sta [Record],y
    txy
    dey
    dey
    bpl CopyWord

    ; One character.
    ldy #0
    sep #%00110000
    .a8
    .i8
    lda [Source],y
    sta [Selected],y
    rep #%00110000
    .a16
    .i16
    bra Rest

    ;; Two bytes, from the end.
    CopyWord:
    lda [Source],y
    sta [Selected],y
    dey
    beq CopyWord
    dey
    bpl CopyWord

    ;; Are there more, or fewer?
    Rest:
    lda Difference
    beq Exit
    bpl InsertRest
    jsr DeleteSelection
    bra Exit

    ;; More: inserts the others.
    InsertRest:
    clc
    lda Source
    adc SelectedLength
    sta Source
    lda #0
    adc Source + 2
    sta Source + 2
    lda Difference
    sta SourceLength
    jsr InsertText
    ldy #EDIT_START
    lda [Record],y
    ldy #EDIT_END
    sta [Record],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Inserts <SourceLength> characters from <Source> on before the selection, which stays selected. What the record has
;; no room for is left out, first from the end of the old text.
.proc InsertText
    ;; The characters that there is no room for.
    TooMany = $00

    ;; The highest number of characters.
    Limit = $02

    lda SourceLength
    bne Start
    rts

    ;; There are characters to insert.
    Start:
    ldy #EDIT_LIMIT
    lda [Record],y
    sta Limit
    ldy #EDIT_START
    lda [Record],y
    cmp Limit
    bcc CheckRoom
    rts

    ;; There is room after the selection's start.
    CheckRoom:
    jsr PointToSelection
    clc
    lda [Record],y
    adc SourceLength
    dec a
    cmp Limit
    bcc CheckLength
    sec
    lda Limit
    sbc [Record],y
    sta SourceLength
    lda [Record],y
    ldy #EDIT_LENGTH
    sta [Record],y
    bra CopyText

    ;; The new characters fit. Does the old text after them?
    CheckLength:
    ldy #EDIT_LENGTH
    clc
    lda [Record],y
    adc SourceLength
    dec a
    cmp Limit
    bcc MoveText
    inc a
    sec
    sbc Limit
    sta TooMany
    sec
    lda [Record],y
    sbc TooMany
    sta [Record],y

    ;; Moves the text after the selection's start up.
    MoveText:
    lda [Record],y
    sec
    ldy #EDIT_START
    sbc [Record],y
    beq CopyText
    tay
    clc
    lda Selected
    adc SourceLength
    sta Pointer
    lda #0
    adc Selected + 2
    sta Pointer + 2
    dey
    dey
    bpl MoveWord

    ; One character.
    ldy #0
    sep #%00110000
    .a8
    .i8
    lda [Selected],y
    sta [Pointer],y
    rep #%00110000
    .a16
    .i16
    bra CopyText

    ;; Two bytes, from the end.
    MoveWord:
    lda [Selected],y
    sta [Pointer],y
    dey
    beq MoveWord
    dey
    bpl MoveWord

    ;; Copies the new characters.
    CopyText:
    ldy SourceLength
    dey
    dey
    bpl CopyWord

    ; One character.
    ldy #0
    sep #%00110000
    .a8
    .i8
    lda [Source],y
    sta [Selected],y
    rep #%00110000
    .a16
    .i16
    bra AddLength

    ;; Two bytes, from the end.
    CopyWord:
    lda [Source],y
    sta [Selected],y
    dey
    beq CopyWord
    dey
    bpl CopyWord

    ;; The text is longer, and the selection is after the new characters.
    AddLength:
    ldy #4
    jsr AddSourceLength
    ldy #32
    jsr AddSourceLength
    ldy #34
    jsr AddSourceLength
    jsr LimitSelection
    rts
.endproc

;; Adds the number of inserted characters to a word of the edit record.
;; In: Y = the place of the word
.proc AddSourceLength
    clc
    lda [Record],y
    adc SourceLength
    sta [Record],y
    rts
.endproc

;; Finds the character that the mouse is at, in the view of the edit record, and stores its place over the mouse's
;; line.
;; Out: carry = set when the mouse isn't in the view
.proc FindCharacter
    ;; The left side of the text.
    TextLeft = $00

    ;; The number of the text's characters, then the place that is guessed.
    Guessed = $18

    ;; How far to go for the next guess, a power of 2.
    Step = $02

    pea 0
    pea 0
    tdc
    clc
    adc #MouseLine
    pha
    clc
    lda Record
    adc #EDIT_VIEW
    tax
    lda Record + 2
    adc #0
    pha
    phx
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    bne InView
    sec
    rts

    ;; Finds the rectangle around all the text. A mouse to its left is at the first character.
    InView:
    stz From
    ldy #EDIT_LENGTH
    lda [Record],y
    sta To
    sta Guessed
    jsr MeasureRange
    lda RangeLeft
    sta TextLeft
    lda MouseColumn
    cmp RangeLeft
    bcs CheckRight
    stz MouseLine
    rts

    ;; A mouse to its right is after the last one.
    CheckRight:
    cmp RangeRight
    bcc Search
    ldy #EDIT_LENGTH
    lda [Record],y
    sta MouseLine
    clc
    rts

    ;; The guesses are the powers of 2 below the length, added or taken away.
    Search:
    ldy #EDIT_VIEW
    lda [Record],y
    sta RangeTop
    ldy #EDIT_VIEW + 4
    lda [Record],y
    sta RangeBottom
    lda #256

    ;; The highest power of 2 below the length.
    HalveStep:
    lsr a
    cmp Guessed
    bcs HalveStep
    sta Step

    ;; Is the mouse left of the character with this number?
    Guess:
    sta Guessed
    pea 0
    pei (TextPointer + 2)
    pei (TextPointer)
    pei (Guessed)
    jsl FIRMWARE_BANK + MeasureCharacters
    clc
    pla
    adc TextLeft
    sta RangeRight
    pea 0
    pea 0
    tdc
    clc
    adc #MouseLine
    pha
    pea 0
    tdc
    clc
    adc #RangeTop
    pha
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    lsr Step
    beq Found
    lda Guessed
    plx
    beq GoRight
    sec
    sbc Step
    bra Guess

    ;; It isn't: a later one.
    GoRight:
    clc
    adc Step
    bra Guess

    ;; The last guess.
    Found:
    lda 1,s
    beq CheckHalf
    dec Guessed

    ;; Is the mouse in the first or the second half of the character?
    CheckHalf:
    pea 0
    ldy Guessed
    lda [TextPointer],y
    and #$00FF
    pha
    ldx #TOOL_CHAR_WIDTH
    jsl ToolDispatcher
    pla
    lsr a
    plx
    beq AddHalf
    pha
    sec
    lda RangeRight
    sbc 1,s
    plx
    bra StoreMiddle

    ;; The place of the character's middle.
    AddHalf:
    clc
    adc RangeRight

    ;; The rectangle ends at the middle.
    StoreMiddle:
    sta RangeRight
    pea 0
    pea 0
    tdc
    clc
    adc #MouseLine
    pha
    pea 0
    tdc
    clc
    adc #RangeTop
    pha
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    bne StorePlace
    inc Guessed

    ;; This is the place.
    StorePlace:
    lda Guessed
    sta MouseLine
    clc
    rts
.endproc

;; Finds the word at a place in the text. Spaces after a word go with it.
;; In: A = the place
;; Out: WordStart = the place of its first character, WordEnd = the place after it and the spaces
.proc FindWord
    tax
    ldy #EDIT_LENGTH
    lda [Record],y
    sta Number
    txy

    ;; Goes back over the spaces at the place.
    SkipSpaces:
    lda [TextPointer],y
    and #$00FF
    cmp #FIRST_IN_WORD
    bcs FindStart
    dey
    bmi StoreStart
    bra SkipSpaces

    ;; Goes back to the first character of the word.
    FindStart:
    dey
    bmi StoreStart
    lda [TextPointer],y
    and #$00FF
    cmp #FIRST_IN_WORD
    bcs FindStart

    ;; The start of the word.
    StoreStart:
    iny
    sty WordStart
    txy

    ;; Goes on to the first space after the place.
    FindSpace:
    cpy Number
    beq StoreEnd
    lda [TextPointer],y
    and #$00FF
    cmp #FIRST_IN_WORD
    bcc FindEnd
    iny
    bra FindSpace

    ;; Goes on over the spaces after it.
    FindEnd:
    iny
    cpy Number
    beq StoreEnd
    lda [TextPointer],y
    and #$00FF
    cmp #FIRST_IN_WORD
    bcc FindEnd

    ;; The end of the word.
    StoreEnd:
    sty WordEnd
    rts
.endproc
