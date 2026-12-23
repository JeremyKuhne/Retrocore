; retrocore: style=strict
;; The filling of a box in ROM 03 that no region cuts and no pen's mask thins ($310C-$3416): <FillBox> comes here
;; then.

;; Fills the box line by line. With the modes copy and exclusive OR and a plain pattern it doesn't call the slab's
;; routine for each line: there is a loop for boxes of one word, of two words, and of more.
;; Keeps: ShapeBottom
.proc FillPlainBox
    ; ShapeBottom has the count of the lines.
    jsl FindEdgesVector
    jsr FindFirstLine
    pei (ShapeBottom)
    lda ShapeBottom
    sec
    sbc LineNumber
    sta ShapeBottom
    lda DrawingMode
    and #$7F
    beq CheckWidth
    cmp #MODE_EXCLUSIVE_OR
    bne ByLines

    ;; It is copy or exclusive OR. How many words does a line have?
    CheckWidth:
    lda LastByte
    sec
    sbc FirstByte
    beq OneWord
    lsr a
    dec a
    beq GoTwoWords
    cmp #UNROLLED_WORDS
    bcs ByLines
    sta Work
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_PATTERN_PLAIN
    cmp #PORT_PATTERN_PLAIN
    bne ByLines
    jmp ManyWords

    ;; It has two.
    GoTwoWords:
    jmp TwoWords

    ;; Any other box: the slab's routine draws each line.
    ByLines:
    jsr FindPatternLine

    ;; Takes the pattern's words for the line, turned over for an inverted mode.
    NextLine:
    lda <PatternWork,x
    sta LinePattern
    lda <PatternWork + 2,x
    sta LinePattern + 2
    lda DrawingMode
    bpl DrawLine
    lda LinePattern
    eor #$FFFF
    sta LinePattern
    lda LinePattern + 2
    eor #$FFFF
    sta LinePattern + 2

    ;; Draws the line.
    DrawLine:
    jsl DrawSlabVector
    dec ShapeBottom
    beq Finish
    lda LineNumber
    clc
    adc #4
    and #QUICKDRAW_PAGE_1 | 31
    sta LineNumber
    tax
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc NextLine
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra NextLine

    ;; Puts the box's bottom back.
    Finish:
    pla
    sta ShapeBottom
    plb
    rtl

    ;; A line has one word.
    OneWord:
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_PATTERN_PLAIN
    cmp #PORT_PATTERN_PLAIN
    bne OneWordLines
    ldx #QUICKDRAW_PAGE_1
    lda <PatternWork,x
    sta LinePattern
    ldx DrawingMode
    bpl OneWordPlain
    eor #$FFFF
    sta LinePattern

    ;; The pattern is plain.
    OneWordPlain:
    ldy FirstByte
    ldx ShapeBottom
    lda DrawingMode
    and #$7F
    beq CopyOnePlain
    lda LinePattern
    and FirstBits
    and LastBits
    sta LinePattern

    ;; Goes on in the next bank, or starts.
    FlipOneNext:
    clc

    ;; Turns bits of a word over.
    FlipOne:
    lda LinePattern
    eor (LinePlace),y
    sta (LinePlace),y
    dex
    beq Finish
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc FlipOne
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra FlipOneNext

    ;; The mode is copy.
    CopyOnePlain:
    lda FirstBits
    and LastBits
    sta FirstBits

    ;; Goes on in the next bank, or starts.
    CopyOneNext:
    clc

    ;; Copies bits of the pattern into a word.
    CopyOne:
    lda LinePattern
    eor (LinePlace),y
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    dex
    beq GoFinish
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc CopyOne
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra CopyOneNext

    ;; It is filled.
    GoFinish:
    jmp Finish

    ;; The pattern isn't plain.
    OneWordLines:
    jsr FindPatternLine
    lda FirstByte
    and #2
    beq HaveWord
    inx
    inx

    ;; X has the place of the word's pattern. <LinePattern> + 2 has $FFFF for an inverted mode.
    HaveWord:
    lda FirstBits
    and LastBits
    sta FirstBits
    stz LinePattern + 2
    lda DrawingMode
    bpl HaveInversion
    dec LinePattern + 2

    ;; <Work> has $FFFF for exclusive OR.
    HaveInversion:
    ldy FirstByte
    stz Work
    lda DrawingMode
    and #$7F
    beq OneLineNext
    dec Work

    ;; Goes on in the next bank, or starts.
    OneLineNext:
    clc

    ;; Draws a line's word.
    OneLine:
    lda <PatternWork,x
    eor LinePattern + 2
    bit Work
    bmi HaveBits
    eor (LinePlace),y

    ;; The bits to turn over are in A.
    HaveBits:
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    dec ShapeBottom
    beq GoFinishToo
    txa
    adc #4
    and #QUICKDRAW_PAGE_1 | 31
    tax
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc OneLine
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra OneLineNext

    ;; It is filled.
    GoFinishToo:
    jmp Finish

    ;; A line has two words.
    TwoWords:
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_PATTERN_PLAIN
    cmp #PORT_PATTERN_PLAIN
    bne TwoWordLines
    ldx #QUICKDRAW_PAGE_1
    lda <PatternWork,x
    sta LinePattern
    ldx DrawingMode
    bpl TwoWordsPlain
    eor #$FFFF
    sta LinePattern

    ;; The pattern is plain.
    TwoWordsPlain:
    ldx ShapeBottom
    lda DrawingMode
    and #$7F
    beq CopyTwoNext
    lda LinePattern
    tay
    and FirstBits
    sta LinePattern
    tya
    and LastBits
    sta LinePattern + 2

    ;; Goes on in the next bank, or starts.
    FlipTwoNext:
    clc

    ;; Turns bits of two words over.
    FlipTwo:
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    lda LinePattern + 2
    eor (LinePlace),y
    sta (LinePlace),y
    dex
    beq GoFinishToo
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc FlipTwo
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra FlipTwoNext

    ;; The mode is copy. Goes on in the next bank, or starts.
    CopyTwoNext:
    clc

    ;; Copies bits of the pattern into two words.
    CopyTwo:
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    lda LinePattern
    eor (LinePlace),y
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    dex
    beq GoFinishToo
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc CopyTwo
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra CopyTwoNext

    ;; The pattern isn't plain. <Work> has $FFFF for exclusive OR.
    TwoWordLines:
    jsr FindPatternLine
    stz Work
    lda DrawingMode
    and #$7F
    beq TwoLineNext
    dec Work

    ;; Goes on in the next bank, or starts.
    TwoLineNext:
    clc

    ;; Draws a line's two words: which of the pattern's comes first?
    TwoLine:
    lda FirstByte
    tay
    and #2
    beq FirstIsFirst
    lda <PatternWork,x
    sta LinePattern + 2
    lda <PatternWork + 2,x
    bra HaveWords

    ;; The first one.
    FirstIsFirst:
    lda <PatternWork + 2,x
    sta LinePattern + 2
    lda <PatternWork,x

    ;; The first word is in A, and the other one in <LinePattern> + 2.
    HaveWords:
    bit DrawingMode
    bpl FirstInverted
    eor #$FFFF

    ;; It is turned over for an inverted mode.
    FirstInverted:
    bit Work
    bmi FirstBitsReady
    eor (LinePlace),y

    ;; The bits to turn over are in A.
    FirstBitsReady:
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    lda LinePattern + 2
    bit DrawingMode
    bpl SecondInverted
    eor #$FFFF

    ;; So is the second one.
    SecondInverted:
    bit Work
    bmi SecondBitsReady
    eor (LinePlace),y

    ;; The bits to turn over are in A.
    SecondBitsReady:
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    dec ShapeBottom
    beq GoFinishThird
    lda LineNumber
    adc #4
    and #QUICKDRAW_PAGE_1 | 31
    sta LineNumber
    tax
    lda LinePlace
    adc PortRowBytes
    sta LinePlace
    bcc TwoLine
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra TwoLineNext

    ;; It is filled.
    GoFinishThird:
    jmp Finish

    ;; A line has more words, and the pattern is plain. The test of its second word is not needed, as it is the same.
    ManyWords:
    ldx #QUICKDRAW_PAGE_1
    lda <PatternWork,x
    sta LinePattern
    cmp <PatternWork + 2,x
    beq SameWords
    brl ByLines

    ;; They are.
    SameWords:
    ldx DrawingMode
    bpl HavePattern
    eor #$FFFF
    sta LinePattern

    ;; Finds where to go into <FlipWords> for as many words as there are between the first and the last one: a word
    ;; takes 7 bytes there.
    HavePattern:
    txa
    and #$7F
    beq FindFill
    lda Work
    asl a
    asl a
    asl a
    sbc Work
    eor #$FFFF
    adc #FlipWords::Return - 2
    bra HaveEntry

    ;; The mode is copy, so it is <FillWords>.
    FindFill:
    lda Work
    asl a
    tax
    lda l:FIRMWARE_BANK + FillEntries,x
    dec a

    ;; <Work> has the address less one, X the pattern, Y the place of the first word, and <LastByte> the distance to
    ;; the last one.
    HaveEntry:
    sta Work
    pei (LastByte)
    ldx LinePattern
    lda LastByte
    sec
    sbc FirstByte
    sta LastByte
    lda FirstByte
    clc
    adc LinePlace
    tay
    lda DrawingMode
    and #$7F
    beq CopyNext
    bra FlipNext

    ;; Copies the pattern into the first word and the last one, and goes to the ones between.
    CopyLine:
    txa
    eor a:0,y
    and FirstBits
    eor a:0,y
    sta a:0,y
    sty LinePlace
    ldy LastByte
    txa
    eor (LinePlace),y
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    ldy LinePlace
    txa
    pea CopyDone - 1
    pei (Work)
    rts

    ;; Goes on with the next line.
    CopyDone:
    dec ShapeBottom
    beq PutLastByte
    tya
    adc PortRowBytes
    tay

    ;; Goes on in the next bank.
    CopyNext:
    bcc CopyLine
    clc
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra CopyLine

    ;; Turns the bits of the first word and the last one over, and goes to the ones between.
    FlipLine:
    txa
    and FirstBits
    eor a:0,y
    sta a:0,y
    sty LinePlace
    ldy LastByte
    txa
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    ldy LinePlace
    pea FlipDone - 1
    pei (Work)
    rts

    ;; Goes on with the next line.
    FlipDone:
    dec ShapeBottom
    beq PutLastByte
    tya
    adc PortRowBytes
    tay

    ;; Goes on in the next bank.
    FlipNext:
    bcc FlipLine
    clc
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra FlipLine

    ;; Puts <LastByte> back.
    PutLastByte:
    pla
    sta LastByte
    jmp Finish
.endproc

;; Finds the pattern's line for the first line of the box.
;; Out: X = the place of the line from <PatternWork>, LineNumber = the same
.proc FindPatternLine
    lda LineNumber
    and #7
    asl a
    asl a
    adc #QUICKDRAW_PAGE_1
    sta LineNumber
    tax
    rts
.endproc
