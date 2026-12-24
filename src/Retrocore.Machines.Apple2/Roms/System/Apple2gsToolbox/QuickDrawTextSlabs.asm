; retrocore: style=strict
;; The way of text from the text buffer to the image ($72F6-$77DF).

;; Draws the text buffer to the image, through <DrawTextBufferVector>. The modes from 4 on change only the pixels of
;; the characters, and skip words without any unless the text is inverted.
.proc DrawTextBuffer
    ;; The offset of the next word in the image.
    ImagePlace = $2A

    ;; The offset of the next word in the text buffer.
    BufferPlace = $2C

    ;; The text's color, for a whole word.
    TextColor = $2E

    ;; The mode of the text. Bit 15 turns the text buffer over.
    TextMode = $30

    ;; The address of the line in the image.
    ImageLine = $B6

    ldy #PORT_TEXT_MODE
    lda [Port],y
    sta TextMode
    jsl ChooseTextSlabVector
.if ROM_VERSION != 0
    stz ImagePlace
    ldy #PORT_FONT_FLAGS
    lda [Port],y
    and #FONT_FLAG_WORD_COLORS
    beq HaveFlag
    dec ImagePlace
.endif

    ;; Bit 15 of <ImagePlace> is 1 for colors that are whole words, which ROM 00 does not have.
    HaveFlag:
    ldy #PORT_TEXT_COLOR
    lda [Port],y
.if ROM_VERSION != 0
    bit ImagePlace
    bmi HaveTextColor
.endif
    tax
    lda PortScb
    jsr ColorToWord

    ;; The text's color.
    HaveTextColor:
    sta TextColor
    ldy #PORT_TEXT_BACK
    lda [Port],y
.if ROM_VERSION != 0
    bit ImagePlace
    bmi HaveBackColor
.endif
    tax
    lda PortScb
    jsr ColorToWord

    ;; The background's color.
    HaveBackColor:
    sta BackColor
    jsl StartTwoScansVector
    lda DrawTop
    sta LineNumber
    jsl ShieldCursorVector
    lda TextMode
    and #$FFFF - MODE_INVERTED
    cmp #4
    bcs CharactersOnly
    jmp NextFull

    ;; The mode changes only the characters.
    CharactersOnly:
    lda RegionsClip
    bne NextLine
    jsl NextTwoScansVector

    ;; A line.
    NextLine:
    lda BufferWords
    sta WordsLeft
    lda BufferFirst
    sta BufferPlace
    lda ImageFirst
    sta ImagePlace
    lda RegionsClip
    beq HaveMask
    jsl NextTwoScansVector

    ;; Has the mask of the line.
    HaveMask:
    bit TextMode
    bmi NextInverted
    bit PortScb - 1
    bmi NextWide

    ;; A word for 320 pixels a line: two words of pixels for each byte.
    NextNarrow:
    ldy BufferPlace
    lda [BufferLine],y
    beq SkipNarrow
    jsl DrawSlabVector
    ldy BufferPlace
    iny
    lda [BufferLine],y
    iny
    sty BufferPlace
    jsl DrawSlabVector
    dec WordsLeft
    bpl NextNarrow
    bra LineDone

    ;; The word has no pixel.
    SkipNarrow:
    iny
    iny
    sty BufferPlace
    lda ImagePlace
    clc
    adc #8
    sta ImagePlace
    dec WordsLeft
    bpl NextNarrow
    bra LineDone

    ;; A word for 640 pixels a line.
    NextWide:
    ldy BufferPlace
    lda [BufferLine],y
    beq SkipWide
    jsl DrawSlabVector
    ldy BufferPlace
    iny
    lda [BufferLine],y
    iny
    sty BufferPlace
    jsl DrawSlabVector
    dec WordsLeft
    bpl NextWide
    bra LineDone

    ;; The word has no pixel.
    SkipWide:
    iny
    iny
    sty BufferPlace
    lda ImagePlace
    inc a
    inc a
    inc a
    inc a
    sta ImagePlace
    dec WordsLeft
    bpl NextWide
    bra LineDone

    ;; A word that is turned over.
    NextInverted:
    ldy BufferPlace
    lda [BufferLine],y
    eor #$FFFF
    jsl DrawSlabVector
    ldy BufferPlace
    iny
    lda [BufferLine],y
    eor #$FFFF
    iny
    sty BufferPlace
    jsl DrawSlabVector
    dec WordsLeft
    bpl NextInverted

    ;; The next line.
    LineDone:
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBank
    inc BufferLine + 2

    ;; The image's line.
    SameBank:
    lda ImageLine
    clc
    adc PortRowBytes
    sta ImageLine
    bcc SameImageBank
    inc ImageLine + 2

    ;; Is there another line?
    SameImageBank:
    inc LineNumber
    dec LinesLeft
    bmi Finish
    jmp NextLine

    ;; The cursor may come back.
    Finish:
    jsl UnshieldCursorVector
    rtl

    ;; A line in a mode that draws the background too.
    NextFull:
    lda BufferWords
    sta WordsLeft
    lda BufferFirst
    sta BufferPlace
    lda ImageFirst
    sta ImagePlace
    jsl NextTwoScansVector
    bit TextMode
    bmi NextInvertedWord

    ;; A word.
    NextWord:
    ldy BufferPlace
    lda [BufferLine],y
    jsl DrawSlabVector
    ldy BufferPlace
    iny
    lda [BufferLine],y
    iny
    sty BufferPlace
    jsl DrawSlabVector
    dec WordsLeft
    bpl NextWord
    bra FullDone

    ;; A word that is turned over.
    NextInvertedWord:
    ldy BufferPlace
    lda [BufferLine],y
    eor #$FFFF
    jsl DrawSlabVector
    ldy BufferPlace
    iny
    lda [BufferLine],y
    eor #$FFFF
    iny
    sty BufferPlace
    jsl DrawSlabVector
    dec WordsLeft
    bpl NextInvertedWord

    ;; The next line.
    FullDone:
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBankToo
    inc BufferLine + 2

    ;; The image's line.
    SameBankToo:
    lda ImageLine
    clc
    adc PortRowBytes
    sta ImageLine
    bcc SameImageBankToo
    inc ImageLine + 2

    ;; Is there another line?
    SameImageBankToo:
    inc LineNumber
    dec LinesLeft
    bpl NextFull
    jsl UnshieldCursorVector
    rtl
.endproc

;; The jumps of <ChooseTextSlab>: eight modes for 640 pixels a line, and eight for 320.
TextSlabJumps:
    jml FIRMWARE_BANK + TextCopy640
    jml FIRMWARE_BANK + TextOr640
    jml FIRMWARE_BANK + TextExclusiveOr640
    jml FIRMWARE_BANK + TextBitClear640
    jml FIRMWARE_BANK + TextForeCopy640
    jml FIRMWARE_BANK + TextForeOr640
    jml FIRMWARE_BANK + TextForeExclusiveOr640
    jml FIRMWARE_BANK + TextForeBitClear640
    jml FIRMWARE_BANK + TextCopy320
    jml FIRMWARE_BANK + TextOr320
    jml FIRMWARE_BANK + TextExclusiveOr320
    jml FIRMWARE_BANK + TextBitClear320
    jml FIRMWARE_BANK + TextForeCopy320
    jml FIRMWARE_BANK + TextForeOr320
    jml FIRMWARE_BANK + TextForeExclusiveOr320
    jml FIRMWARE_BANK + TextForeBitClear320

;; Sets the first of <QuickDrawVectors> for the mode of the text, through <ChooseTextSlabVector>.
;; In: A = the mode
.proc ChooseTextSlab
    bit PortScb - 1
    bpl Narrow
    and #$7F
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + TextSlabJumps,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + TextSlabJumps + 2,x
    sta DrawSlabVector + 2
    rtl

    ;; For 320 pixels a line.
    Narrow:
    and #$7F
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + TextSlabJumps + 32,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + TextSlabJumps + 34,x
    sta DrawSlabVector + 2
    rtl
.endproc

;; Copies the text's color and the background's. For 320 pixels a line: eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
.proc TextCopy320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    sta TextBits
    ldy DrawTextBuffer::ImagePlace
    lda [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    eor #$FFFF
    and BackColor
    ora TextBits
    sta TextBits
    lda [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Copies the text's color and the background's. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
.proc TextCopy640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    sta TextBits
    ldy DrawTextBuffer::ImagePlace
    lda [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns on the bits of the text's color and the background's (OR). For 320 pixels a line: eight pixels, two words of
;; the image.
;; In: A = the eight bits of the text buffer
.proc TextOr320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    eor #$FFFF
    and BackColor
    ora TextBits
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns on the bits of the text's color and the background's (OR). For 640 pixels a line: eight pixels, a word of the
;; image.
;; In: A = the eight bits of the text buffer
.proc TextOr640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
.proc TextExclusiveOr320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    eor #$FFFF
    and BackColor
    ora TextBits
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
.proc TextExclusiveOr640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns off the bits of the text's color and the background's (bit clear). For 320 pixels a line: eight pixels, two
;; words of the image.
;; In: A = the eight bits of the text buffer
.proc TextBitClear320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    eor #$FFFF
    and BackColor
    ora TextBits
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns off the bits of the text's color and the background's (bit clear). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
.proc TextBitClear640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    eor #$FFFF
    and BackColor
    ora TextBits
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Copies the text's color to the pixels of the characters. For 320 pixels a line: eight pixels, two words of the
;; image.
;; In: A = the eight bits of the text buffer
.proc TextForeCopy320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    tay
    and DrawTextBuffer::TextColor
    sta TextBits
    tya
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Copies the text's color to the pixels of the characters. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeCopy640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tax
    and DrawTextBuffer::TextColor
    sta TextBits
    txa
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta TextKeptBits
    lda [PixelMask],y
    and TextBits
    ora TextKeptBits
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 320 pixels a line: eight pixels,
;; two words of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeOr320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeOr640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    ora [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeExclusiveOr320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeExclusiveOr640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 320 pixels a line: eight
;; pixels, two words of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeBitClear320
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tyx
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    txa
    and DrawTextBuffer::TextColor
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 640 pixels a line: eight
;; pixels, a word of the image.
;; In: A = the eight bits of the text buffer
.proc TextForeBitClear640
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    and DrawTextBuffer::TextColor
    ldy DrawTextBuffer::ImagePlace
    and [PixelMask],y
    eor #$FFFF
    and [DrawTextBuffer::ImageLine],y
    sta [DrawTextBuffer::ImageLine],y
    iny
    iny
    sty DrawTextBuffer::ImagePlace
    rtl
.endproc
