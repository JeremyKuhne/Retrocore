; retrocore: style=strict
;; The drawing of ROM 03 with a fast font ($7DED-$81E0): plain text on the screen that nothing cuts goes from the font
;; straight into the image, without the text buffer. The font has an image for each place of a character in a byte of
;; the screen, so it needs no shifts.

;; Draws one character with the fast font, when all of it is in the clip and in the image. Otherwise it goes back to
;; <DrawOneCharacter>, which draws it with the text buffer. <DrawTop> and the three after it get the character's box,
;; for the cursor's shield.
;; In: PenLeft = the pen's column
.proc DrawOneFast
    ; The lines below the base line, against the clip.
    ldy #PORT_PEN_PLACE
    lda [Port],y
    clc
    adc FontDescent
    cmp DrawBottom
    beq HaveBottom
    bpl NotFast

    ;; The bottom shows. Do the top and the left edge?
    HaveBottom:
    sta DrawBottom
    sec
    sbc FontDescent
    sbc FontAscent
    sta FastLine
    cmp DrawTop
    bmi NotFast
    sta DrawTop
    lda PenLeft
    sta FastColumn
    cmp DrawLeft
    bmi NotFast
    sta DrawLeft
    jsl FindCharacterVector

    ; Its image isn't wider than this.
    cmp #FAST_FONT_WIDEST + 1
    bcc HaveWidth
    lda #FAST_FONT_WIDEST

    ;; Does the right edge show?
    HaveWidth:
    clc
    sta FastWidth
    adc FastColumn
    cmp DrawRight
    bpl NotFast
    sta DrawRight
    bra AllShows

    ;; It doesn't show as a whole.
    NotFast:
    brl DrawOneCharacter::ReadWholeFont

    ;; The line and the column in the image.
    AllShows:
    lda FastLine
    sec
    sbc BoundsTop
    sta FastLine
    bmi NotFast
    lda FastColumn
    sec
    sbc BoundsLeft
    sta FastColumn
    bmi NotFast
    jsl ShieldCursorVector
    stz MoreCharacters
    lda PortRowBytes

    ; For a line of the screen: 32 times the line's number, and 128 times.
    cmp #160
    bne Multiply
    lda FastLine
    cmp #400
    bcs OtherLine
    asl a
    asl a
    asl a
    asl a
    asl a
    sta LineProduct
    asl a
    asl a
    clc
    adc LineProduct
    ldx #0
    bra HaveLine

    ;; Any other line of the screen.
    OtherLine:
    lda PortRowBytes

    ;; Multiplies the line's number by the size of a line.
    Multiply:
    sta LineFactor
    lda FastLine
    sta LineProduct
    jsr MultiplyLine

    ;; The address of the line, and of the character's first byte.
    HaveLine:
    adc PortImage
    sta FastTarget
    txa
    adc PortImage + 2
    sta FastTarget + 2
    lda FastColumn
    lsr a
    lsr a
    clc
    adc FastTarget
    sta FastTarget
    bcc DrawCharacter
    inc FastTarget + 2

    ;; Draws the character at <FastTarget>, and moves the pen. <DrawCharactersFast> calls it here.
    DrawCharacter:
    lda FastWidth
    clc
    adc PenLeft
    sta PenLeft
    lda FastColumn
    and #3
    bne Shifted
    stz FastShift
    adc FastWidth
    and #7
    asl a
    tax
    lda FIRMWARE_BANK + FastLastMasks,x
    sta FastLastBits
    lda Character
    asl a
    adc #FAST_FONT_PLACES
    tay
    lda [FastWidths],y
    adc FastImages
    sta FastSource
    lda FastImages + 2
    sta FastSource + 2
    bcc GoDraw
    inc FastSource + 2

    ;; Draws it.
    GoDraw:
    bra Draw

    ;; It starts within a byte: takes the image for its first pixel, and the mask for the pixels before it.
    Shifted:
    sta FastShift
    asl a
    tax
    lda FIRMWARE_BANK + FastFirstMasks,x
    sta FastFirstBits
    txa
    lsr a
    adc FastWidth
    and #7
    asl a
    tax
    lda FIRMWARE_BANK + FastLastMasks,x
    sta FastLastBits
    lda FastShift
    asl a
    asl a
    tax
    lda Character
    asl a
    adc #FAST_FONT_PLACES
    tay
    lda [FastWidths],y
    adc FastImages,x
    sta FastSource
    lda FastImages + 2,x
    sta FastSource + 2
    bcc Draw
    inc FastSource + 2

    ;; Copies the image. Is this the only character?
    Draw:
    jsr DrawFastImage
    lda MoreCharacters
    bne Return
    lda PenLeft
    ldy #PORT_PEN_PLACE + 2
    sta [Port],y
    jsl UnshieldCursorVector
    brl DrawOneCharacter::Done

    ;; There may be more.
    Return:
    rts
.endproc

;; Gets the fast font of the port, whose handle has bit 31 set, and goes on as <ReadFastFont>, whose results it
;; has. Far: a jsl calls it.
.proc ReadPortFastFont
    ldy #PORT_FONT
    lda [Port],y
    sta FastWidths
    iny
    iny
    lda [Port],y
    sta FastWidths + 2
.endproc

;; Finds the parts of a fast font. Far: a jsl calls it.
;; In: FastWidths = the font's handle
;; Out: FastWidths = the address of the characters' widths, with bit 31 set, FastImages = the addresses of the four
;;   images, FontAscent = the lines above the base line, FontDescent = the lines below it, FontRowBytes = the bytes of
;;   an image's line, FontWidest = the widest character
.proc ReadFastFont
    ldy #2
    lda [FastWidths],y
    tax
    lda [FastWidths]
    sta FastWidths
    txa
    ora #$8000
    sta FastWidths + 2
    tax
    lda FastWidths
    clc
    adc #FAST_FONT_IMAGES
    bcc HaveFirst
    inx
    clc

    ;; The image for a character that starts at a byte's first pixel.
    HaveFirst:
    stx FastImages + 2
    sta FastImages
    ldy #FAST_FONT_IMAGE_SIZE
    adc [FastWidths],y
    bcc HaveSecond
    inx
    clc

    ;; The one for the second pixel.
    HaveSecond:
    stx FastImages + 6
    sta FastImages + 4
    adc [FastWidths],y
    bcc HaveThird
    inx
    clc

    ;; The one for the third.
    HaveThird:
    stx FastImages + 10
    sta FastImages + 8
    adc [FastWidths],y
    bcc HaveFourth
    inx
    clc

    ;; The one for the fourth.
    HaveFourth:
    stx FastImages + 14
    sta FastImages + 12
    ldy #FAST_FONT_ASCENT
    lda [FastWidths],y
    sta FontAscent
    ldy #FAST_FONT_DESCENT
    lda [FastWidths],y
    sta FontDescent
    ldy #FAST_FONT_ROW_BYTES
    lda [FastWidths],y
    sta FontRowBytes
    ldy #FAST_FONT_WIDEST_PLACE
    lda [FastWidths],y
    sta FontWidest
    lda FastWidths
    clc
    adc #FAST_FONT_WIDTHS
    sta FastWidths
    bcc Return
    inc FastWidths + 2

    ;; Returns.
    Return:
    rtl
.endproc

;; Multiplies the line's number by the size of a line.
;;
;; A bug of Apple's: the bits that <LineFactor> loses as it doubles are lost for X too, and the carry can come back set.
;; So this is right only for products below 65,536.
;; In: LineProduct = the line's number, LineFactor = the bytes of a line
;; Out: A = the product's low word, X = its high word
.proc MultiplyLine
    ldx #0
    lda #0

    ;; Is the next bit of the line's number set?
    NextBit:
    lsr LineProduct
    beq LastBit
    bcc Double
    clc
    adc LineFactor
    bcc Double
    inx

    ;; Doubles the size.
    Double:
    asl LineFactor
    bra NextBit

    ;; It was the last one that is set.
    LastBit:
    bcc Return
    clc
    adc LineFactor
    bcc Return
    inx

    ;; Returns.
    Return:
    rts
.endproc

;; The bits of a character's first word for a start at each of the four pixels.
FastFirstMasks:
    .byte $FF, $FF, $3F, $FF, $0F, $FF, $03, $FF

;; The bits of its last word, for the count of its pixels in there.
FastLastMasks:
    .byte $FF, $FF, $C0, $00, $F0, $00, $FC, $00, $FF, $00, $FF, $C0, $FF, $F0, $FF, $FC

;; Copies the image of a character to the screen, or with the mode foreCopy hands on to <DrawBlackImage>. A character
;; of one, two or three words has its own routine.
;;
;; A character without a width at the start of a byte would go wrong here: the first entry of <AlignedRoutines> is the
;; end of its caller, which takes a byte of the return address for the data bank. The font has no such character.
;; In: FastTarget = the address in the image, FastSource = the address in the font, FastShift = the pixels before the
;;   character in its first byte, FastWidth = its pixels, FastFirstBits = the mask of the first word if <FastShift>
;;   isn't 0, FastLastBits = the one of the last word
.proc DrawFastImage
    lda FontAscent
    clc
    adc FontDescent
    sta FastLinesLeft
    phb
    pei (FastTarget + 1)
    plb
    plb
    lda FastMode
    cmp #MODE_FORE_COPY
    bne Copy
    brl DrawBlackImage

    ;; The mode is copy. Is the character's start the word's?
    Copy:
    lda FastShift
    bne DrawShiftedImage
    lda FastWidth
    adc #7
    lsr a
    lsr a
    lsr a
    cmp #4
    bcs CopyManyWords
    asl a
    tax
    jsr (AlignedRoutines,x)

    ;; Returns.
    Done:
    plb
    rts
.endproc

;; The routine of <DrawFastImage> for each count of words.
AlignedRoutines:
    .word DrawFastImage::Done, CopyOneWord, CopyTwoWords, CopyThreeWords

;; Copies the image of a character that doesn't start with a word, for <DrawFastImage>. The mask is kept for the next
;; character.
.proc DrawShiftedImage
    lda FastShift
    clc
    adc FastWidth
    adc #7
    lsr a
    lsr a
    lsr a
    cmp #4
    bcs CopyManyWords
    asl a
    tax
    pei (FastFirstBits)
    jsr (ShiftedRoutines,x)

    ;; Returns.
    Done:
    pla
    sta FastFirstBits
    plb
    rts
.endproc

;; The routine of <DrawShiftedImage> for each count of words.
ShiftedRoutines:
    .word DrawShiftedImage::Done, ShiftOneWord, ShiftTwoWords, ShiftThreeWords

;; Copies the lines of a character of four words or more, for <DrawFastImage>.
;;
;; Nothing gets here: a character is 12 pixels wide at most, which is two words with any shift. Without a shift it
;; would use the first word's mask of the last character that had one.
;; In: A = the count of the words
.proc CopyManyWords
    asl a
    sbc #1
    sta FastWidth
    lda [FastSource]
    eor (FastTarget)
    and FastFirstBits
    eor (FastTarget)
    sta (FastTarget)
    ldy #2

    ;; Copies a word.
    NextWord:
    lda [FastSource],y
    sta (FastTarget),y
    iny
    iny
    cpy FastWidth
    bcc NextWord
    lda [FastSource],y
    eor (FastTarget),y
    and FastLastBits
    eor (FastTarget),y
    sta (FastTarget),y
    dec FastLinesLeft
    beq Return
    lda PortRowBytes
    clc
    adc FastTarget
    sta FastTarget
    bcc NextRow
    jsr NextTargetBank

    ;; Goes on to the next line.
    NextRow:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    ldy #0
    bra NextWord

    ;; Returns.
    Return:
    plb
    rts
.endproc

;; Copies the lines of a character that is one word wide and starts with the word.
.proc CopyOneWord
    ldx FastLinesLeft

    ;; Copies the bits of a line.
    NextRow:
    lda [FastSource]
    eor (FastTarget)
    and FastLastBits
    eor (FastTarget)
    sta (FastTarget)
    dex
    beq Return
    lda PortRowBytes
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; Goes on to the next line of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    bra NextRow

    ;; Has all lines.
    Return:
    rts
.endproc

;; Copies the lines of a character that is two words wide and starts with a word.
.proc CopyTwoWords
    ldx FastLinesLeft
    ldy #2

    ;; Copies the two words of a line.
    NextRow:
    lda [FastSource]
    sta (FastTarget)
    lda [FastSource],y
    eor (FastTarget),y
    and FastLastBits
    eor (FastTarget),y
    sta (FastTarget),y
    dex
    beq Return
    lda PortRowBytes
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; Goes on to the next line of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    bra NextRow

    ;; Has all lines.
    Return:
    rts
.endproc

;; Copies the lines of a character that is three words wide and starts with a word. No character is that wide.
.proc CopyThreeWords
    ldx FastLinesLeft

    ;; Copies the three words of a line.
    NextRow:
    ldy #2
    lda [FastSource]
    sta (FastTarget)
    lda [FastSource],y
    sta (FastTarget),y
    ldy #4
    lda [FastSource],y
    eor (FastTarget),y
    and FastLastBits
    eor (FastTarget),y
    sta (FastTarget),y
    dex
    beq Return
    lda PortRowBytes
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; Goes on to the next line of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    bra NextRow

    ;; Has all lines.
    Return:
    rts
.endproc

;; Copies the lines of a character that is within one word.
.proc ShiftOneWord
    lda FastLastBits
    and FastFirstBits
    sta FastLastBits
    brl CopyOneWord
.endproc

;; Copies the lines of a character that is within two words, and doesn't start with the first pixel.
.proc ShiftTwoWords
    ldx FastLinesLeft
    ldy #2

    ;; Copies the bits of a line.
    NextRow:
    lda [FastSource]
    eor (FastTarget)
    and FastFirstBits
    eor (FastTarget)
    sta (FastTarget)
    lda [FastSource],y
    eor (FastTarget),y
    and FastLastBits
    eor (FastTarget),y
    sta (FastTarget),y
    dex
    beq Return
    lda PortRowBytes
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; Goes on to the next line of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    bra NextRow

    ;; Has all lines.
    Return:
    rts
.endproc

;; Copies the lines of a character that is within three words, and doesn't start with the first pixel. No character is
;; that wide.
.proc ShiftThreeWords
    ldx FastLinesLeft

    ;; Copies the bits of a line.
    NextRow:
    ldy #2
    lda [FastSource]
    eor (FastTarget)
    and FastFirstBits
    eor (FastTarget)
    sta (FastTarget)
    lda [FastSource],y
    sta (FastTarget),y
    ldy #4
    lda [FastSource],y
    eor (FastTarget),y
    and FastLastBits
    eor (FastTarget),y
    sta (FastTarget),y
    dex
    beq Return
    lda PortRowBytes
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; Goes on to the next line of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    bra NextRow

    ;; Has all lines.
    Return:
    rts
.endproc

;; Makes the next bank the data bank, for the image's lines after a bank's end.
;; Out: carry = clear
.proc NextTargetBank
    phb
    pla
    inc a
    pha
    plb
    clc
    rts
.endproc

;; Draws the black pixels of a character, for the mode foreCopy. The others stay. It takes what <DrawFastImage>
;; does, with the image's bank as the data bank, and the caller's on the stack.
.proc DrawBlackImage
    lda FastShift
    bne HaveFirst
    dec a
    sta FastFirstBits
    inc a

    ;; The masks have ones where the screen stays.
    HaveFirst:
    clc
    adc FastWidth
    adc #7
    lsr a
    lsr a
    lsr a
    asl a
    sbc #1
    sta FastWidth
    lda FastFirstBits
    eor #$FFFF
    sta FastFirstBits
    lda FastLastBits
    eor #$FFFF
    sta FastLastBits

    ;; How many words does a line have?
    NextRow:
    ldy #2
    lda FastWidth
    cmp #2
    bcs NotOne
    lda [FastSource]
    ora FastFirstBits
    ora FastLastBits
    and (FastTarget)
    sta (FastTarget)
    bra NextLine

    ;; It has more than one.
    NotOne:
    bne Many
    lda [FastSource]
    ora FastFirstBits
    and (FastTarget)
    sta (FastTarget)
    bra LastWord

    ;; It has more than two.
    Many:
    lda [FastSource]
    ora FastFirstBits
    and (FastTarget)
    sta (FastTarget)

    ;; Draws a word.
    NextWord:
    lda [FastSource],y
    and (FastTarget),y
    sta (FastTarget),y
    iny
    iny
    cpy FastWidth
    bcc NextWord

    ;; Draws the last word.
    LastWord:
    lda [FastSource],y
    ora FastLastBits
    and (FastTarget),y
    sta (FastTarget),y

    ;; Goes on to the next line of the image.
    NextLine:
    dec FastLinesLeft
    beq Return
    lda PortRowBytes
    clc
    adc FastTarget
    sta FastTarget
    bcc SameBank
    jsr NextTargetBank

    ;; And of the font.
    SameBank:
    lda FontRowBytes
    adc FastSource
    sta FastSource
    bcc GoOn
    inc FastSource + 2
    clc

    ;; Goes on.
    GoOn:
    brl NextRow

    ;; Has all lines.
    Return:
    plb
    rts
.endproc
