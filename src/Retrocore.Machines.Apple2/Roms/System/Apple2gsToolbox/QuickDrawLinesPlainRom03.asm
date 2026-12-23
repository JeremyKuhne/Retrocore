; retrocore: style=strict
;; The drawing of a line in ROM 03 that no region cuts and no pen's mask thins ($3794-$38C6): <StdLine> comes here
;; then.

;; Draws the spans of a line, from its first row to its last. With a pattern whose words are all the same it doesn't
;; look for each row's. For exclusive OR it draws a span within one word itself.
;; In: Work = bit 14 set for exclusive OR. The modes OR and bit clear come with what the word had before
.proc DrawPlainLine
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST | PORT_PATTERN_PLAIN
    cmp #PORT_FAST | PORT_PATTERN_PLAIN
    bne WithRows
    jmp Plain

    ;; X and <LineNumber> have the place of the row's pattern, and <ShapeBottom> the count of the rows.
    WithRows:
    lda ShapeBottom
    sec
    sbc LineNumber
    sta ShapeBottom
    lda LineNumber
    and #7
    asl a
    asl a
    adc #QUICKDRAW_PAGE_1
    sta LineNumber
    tax

    ;; Takes the row's pattern, turned over for an inverted mode.
    NextRow:
    lda <PatternWork,x
    sta LinePattern
    lda <PatternWork + 2,x
    sta LinePattern + 2
    lda DrawingMode
    bpl FindRight
    lda LinePattern
    eor #$FFFF
    sta LinePattern
    lda LinePattern + 2
    eor #$FFFF
    sta LinePattern + 2

    ;; The span ends at the line's end at most.
    FindRight:
    lda SpanRight + 2
    cmp OuterRight
    bmi HaveRight
    lda OuterRight

    ;; It starts at the line's start at least.
    HaveRight:
    sta ShapeRight
    lda SpanLeft + 2
    cmp StartLeft
    bpl HaveLeft
    lda StartLeft

    ;; Is there anything of it?
    HaveLeft:
    sta ShapeLeft
    cmp ShapeRight
    bpl StepRow
    jsl FindEdgesVector
    ldx FirstByte
    cpx LastByte
    bne DrawSpan
    bit Work
    bvs FlipWord

    ;; Draws it.
    DrawSpan:
    jsl DrawSlabVector

    ;; Goes on to the next row: moves both edges by the slope.
    StepRow:
    lda LineNumber
    clc
    adc #4
    and #QUICKDRAW_PAGE_1 | 31
    sta LineNumber
    tax
    dec ShapeBottom
    beq GoFinish
    lda SpanLeft
    clc
    adc LineSlope
    sta SpanLeft
    lda SpanLeft + 2
    adc LineSlope + 2
    sta SpanLeft + 2
    lda SpanRight
    clc
    adc LineSlope
    sta SpanRight
    lda SpanRight + 2
    adc LineSlope + 2
    sta SpanRight + 2
    lda LinePlace
    clc
    adc PortRowBytes
    sta LinePlace
    bcc NextRow
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    brl NextRow

    ;; It is within a word, and the mode is exclusive OR.
    FlipWord:
    ; A has <LastBits> from <FindEdges>.
    txy
    and LinePattern
    and FirstBits
    eor [LinePlace],y
    sta [LinePlace],y
    bra StepRow

    ;; The line is drawn.
    GoFinish:
    brl StdLine::Finish

    ;; All rows have the same pattern.
    Plain:
    lda ShapeBottom
    sec
    sbc LineNumber
    sta ShapeBottom
    ldx #QUICKDRAW_PAGE_1
    lda <PatternWork,x
    sta LinePattern
    sta LinePattern + 2
    lda DrawingMode
    bpl NextPlainRow
    lda LinePattern
    eor #$FFFF
    sta LinePattern
    sta LinePattern + 2

    ;; The span ends at the line's end at most.
    NextPlainRow:
    lda SpanRight + 2
    cmp OuterRight
    bmi HavePlainRight
    lda OuterRight

    ;; It starts at the line's start at least.
    HavePlainRight:
    sta ShapeRight
    lda SpanLeft + 2
    cmp StartLeft
    bpl HavePlainLeft
    lda StartLeft

    ;; Is there anything of it?
    HavePlainLeft:
    sta ShapeLeft
    cmp ShapeRight
    bpl StepPlainRow
    jsl FindEdgesVector
    ldx FirstByte
    cpx LastByte
    bne DrawPlainSpan
    bit Work
    bvs FlipPlainWord

    ;; Draws it.
    DrawPlainSpan:
    jsl DrawSlabVector

    ;; Goes on to the next row: moves both edges by the slope.
    StepPlainRow:
    dec ShapeBottom
    beq GoFinish
    lda SpanLeft
    clc
    adc LineSlope
    sta SpanLeft
    lda SpanLeft + 2
    adc LineSlope + 2
    sta SpanLeft + 2
    lda SpanRight
    clc
    adc LineSlope
    sta SpanRight
    lda SpanRight + 2
    adc LineSlope + 2
    sta SpanRight + 2
    lda LinePlace
    clc
    adc PortRowBytes
    sta LinePlace
    bcc NextPlainRow
    inc LinePlace + 2
    pei (LinePlace + 1)
    plb
    plb
    bra NextPlainRow

    ;; It is within a word, and the mode is exclusive OR.
    FlipPlainWord:
    txy
    and LinePattern
    and FirstBits
    eor [LinePlace],y
    sta [LinePlace],y
    bra StepPlainRow
.endproc
