; retrocore: style=strict
;; The drawing of a line of a shape for each mode of the pen in ROM 03 ($24D0-$2D91), which is faster than ROM 01's. A
;; line goes from <FirstByte> to <LastByte>, a word at a time, and the pattern has two words for it.

;; Copies the pattern, where the mask of the clip and the pen's mask let it.
.proc DrawCopyMasked
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    cpx #1
    beq LastSecond
    dex

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    eor (LinePlace),y
    and [PixelMask],y
    and LineMask + 2
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    eor (LinePlace),y
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    eor (LinePlace),y
    and LastBits
    and [PixelMask],y
    and LineMask + 2
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    eor (LinePlace),y
    and LastBits
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns the bits of the pattern on (OR), where the mask of the clip and the pen's mask let it.
.proc DrawOrMasked
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    and [PixelMask],y
    and LineMask
    ora (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    cpx #1
    beq LastSecond
    dex

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    and [PixelMask],y
    and LineMask + 2
    ora (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    and [PixelMask],y
    and LineMask
    ora (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    and LastBits
    and [PixelMask],y
    and LineMask + 2
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    and LastBits
    and [PixelMask],y
    and LineMask
    ora (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns the bits of the pattern over (exclusive OR), where the mask of the clip and the pen's mask let it.
.proc DrawExclusiveOrMasked
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    cpx #1
    beq LastSecond
    dex

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    and [PixelMask],y
    and LineMask + 2
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    and LastBits
    and [PixelMask],y
    and LineMask + 2
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    and LastBits
    and [PixelMask],y
    and LineMask
    eor (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns the bits of the pattern off (BIC), where the mask of the clip and the pen's mask let it.
.proc DrawBitClearMasked
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    and [PixelMask],y
    and LineMask
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    cpx #1
    beq LastSecond
    dex

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    and [PixelMask],y
    and LineMask + 2
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    and [PixelMask],y
    and LineMask
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    and LastBits
    and [PixelMask],y
    and LineMask + 2
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    and LastBits
    and [PixelMask],y
    and LineMask
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns the bits of the pattern over (exclusive OR).
.proc DrawExclusiveOr
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the whole words between the first and the last one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    beq OneWord
    lsr a
    dec a
    beq TwoWords
    tax
    lda LinePattern
    cmp LinePattern + 2
    beq Plain
    ldy FirstByte
    lda LinePattern
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2

    ;; Draws the last word, and puts the pattern's words back.
    LastWord:
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    bra LastWord

    ;; The first word is the last one too.
    OneWord:
    ldy FirstByte
    lda LinePattern
    and FirstBits
    bra LastWord

    ;; There is no word between the first and the last one.
    TwoWords:
    ldy FirstByte
    lda LinePattern
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    bra LastSecond

    ;; Both words of the pattern are the same: the data bank and Y give the place, and the words between the edges are
    ;; drawn without a loop.
    Plain:
    phb
    lda FirstByte
    clc
    adc LinePlace
    tay
    bcc PlainFirst
    jsr NextDataBank

    ;; The first word.
    PlainFirst:
    lda LinePattern
    and FirstBits
    eor a:0,y
    sta a:0,y

    ; A counts the words, and X has the pattern.
    txa
    ldx LinePattern

    ;; Do the words fit in one go?
    ;;
    ;; A bug of Apple's: a part has <UNROLLED_WORDS> words, but the count goes down by one less. So each part draws
    ;; one word too many: the first one is all of the last word, and those of further parts are past the end.
    NextPart:
    cmp #UNROLLED_WORDS
    bcc LastPart
    sbc #UNROLLED_WORDS - 1
    pha
    jsr FlipWords
    tya
    clc
    adc #UNROLLED_WORDS * 2
    tay
    bcc SameBank
    jsr NextDataBank

    ;; Goes on.
    SameBank:
    pla
    bra NextPart

    ;; Goes into <FlipWords> as many words from its end as are left: a word takes 7 bytes there.
    LastPart:
    sta Work
    asl a
    asl a
    asl a
    sbc Work
    eor #$FFFF
    adc #FlipWords::Return - 2
    pea AfterWords - 1
    pha
    rts

    ;; The last word.
    AfterWords:
    plb
    ldy LastByte
    txa
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns bits over in <UNROLLED_WORDS> words, from the last one down.
;; In: X = the bits, Y = the place before the first word, in the data bank
;; Entry:
;;   Return = returns
.proc FlipWords
    .repeat UNROLLED_WORDS, i
    txa
    eor a:(UNROLLED_WORDS - i) * 2,y
    sta a:(UNROLLED_WORDS - i) * 2,y
    .endrepeat

    ;; Returns.
    Return:
    rts
.endproc

;; Copies the pattern.
.proc DrawCopy
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the whole words between the first and the last one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    beq OneWord
    lsr a
    dec a
    beq TwoWords
    tax
    lda LinePattern
    cmp LinePattern + 2
    beq Plain
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2

    ;; Finds the bits of the last word that change.
    LastWord:
    eor (LinePlace),y

    ;; Draws the last word, and puts the pattern's words back.
    DrawLast:
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    bra LastWord

    ;; The first word is the last one too.
    OneWord:
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    and FirstBits
    bra DrawLast

    ;; There is no word between the first and the last one.
    TwoWords:
    ldy FirstByte
    lda LinePattern
    eor (LinePlace),y
    and FirstBits
    eor (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    bra LastSecond

    ;; Both words of the pattern are the same: the data bank and Y give the place, and the words between the edges are
    ;; drawn without a loop.
    Plain:
    phb
    lda FirstByte
    clc
    adc LinePlace
    tay
    bcc PlainFirst
    jsr NextDataBank

    ;; The first word.
    PlainFirst:
    lda LinePattern
    eor a:0,y
    and FirstBits
    eor a:0,y
    sta a:0,y

    ; A counts the words.
    txa

    ;; Do the words fit in one go? <DrawExclusiveOr::NextPart> has the same bug.
    NextPart:
    cmp #UNROLLED_WORDS
    bcc LastPart
    sbc #UNROLLED_WORDS - 1
    pha
    lda LinePattern
    jsr FillWords
    tya
    clc
    adc #UNROLLED_WORDS * 2
    tay
    bcc SameBank
    jsr NextDataBank

    ;; Goes on.
    SameBank:
    pla
    bra NextPart

    ;; Goes into <FillWords> as many words from its end as are left, and draws the last word.
    LastPart:
    asl a
    tax
    lda LinePattern
    jsr (FillEntries,x)
    plb
    ldy LastByte
    lda LinePattern
    eor (LinePlace),y
    and LastBits
    eor (LinePlace),y
    sta (LinePlace),y
    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Fills <UNROLLED_WORDS> words, from the last one down.
;; In: A = the bits, Y = the place before the first word, in the data bank
;; Entry:
;;   Return = returns
.proc FillWords
    .repeat UNROLLED_WORDS, i
    sta a:(UNROLLED_WORDS - i) * 2,y
    .endrepeat

    ;; Returns.
    Return:
    rts
.endproc

;; Where to go into <FillWords> for each number of words: the last ones store the first words.
FillEntries:
    .repeat UNROLLED_WORDS, i
    .word FillWords::Return - i * 3
    .endrepeat

;; Makes the next bank the data bank.
.proc NextDataBank
    phb
    pla
    inc a
    pha
    plb
    rts
.endproc

;; Turns the bits of the pattern on (OR).
.proc DrawOr
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    ora (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    dex
    bne NextTwo
    bra LastSecond

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    ora (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    ora (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    and LastBits
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    and LastBits
    ora (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc

;; Turns the bits of the pattern off (BIC).
.proc DrawBitClear
    ; When the line starts at an odd word, the pattern's words change places, so that the first one is always first.
    lda FirstByte
    and #2
    beq CountWords
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; X counts the words after the first one.
    CountWords:
    lda LastByte
    sec
    sbc FirstByte
    lsr a
    tax
    ldy FirstByte
    lda LinePattern
    and FirstBits

    ; When the first word is the last one too, both edges count.
    cpx #0
    bne FirstWord
    and LastBits

    ;; The first word.
    FirstWord:
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    cpx #0
    beq Finish
    iny
    iny
    cpx #1
    beq LastSecond
    dex

    ;; Two whole words.
    NextTwo:
    lda LinePattern + 2
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    beq LastFirst
    lda LinePattern
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    iny
    iny
    dex
    bne NextTwo

    ;; The last word is one of the pattern's second words.
    LastSecond:
    lda LinePattern + 2
    and LastBits
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Puts the pattern's words back.
    Finish:
    lda FirstByte
    and #2
    beq Done
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    Done:
    rtl

    ;; The last word is one of the pattern's first words.
    LastFirst:
    lda LinePattern
    and LastBits
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    lda FirstByte
    and #2
    beq AlsoDone
    ldx LinePattern
    lda LinePattern + 2
    sta LinePattern
    stx LinePattern + 2

    ;; Returns.
    AlsoDone:
    rtl
.endproc
