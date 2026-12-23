; retrocore: style=strict
;; The copying of a line of pixels, for each mode, from the first word to the last or back, with and without a shift
;; ($26A9-$314C). Bit 6 of the status register, V, is 1 to turn the source over.

;; Copies a line, shifted.
.proc CopyShiftedForward
    stz CarriedBits
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ora KeptBits
    ldy TargetIndex
    bmi WordDone
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    lda NextCarriedBits
    sta CarriedBits
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line on (OR), shifted.
.proc OrShiftedForward
    stz CarriedBits
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    ora (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    lda NextCarriedBits
    sta CarriedBits
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line over (exclusive OR), shifted.
.proc ExclusiveOrShiftedForward
    stz CarriedBits
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    eor (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    lda NextCarriedBits
    sta CarriedBits
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line off (bit clear), shifted.
.proc BitClearShiftedForward
    stz CarriedBits
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    iny
    iny
    sty SourceIndex
    jsl FIRMWARE_BANK + ShiftCarry
    sta NextCarriedBits
    lda SourceBits
    jsl FIRMWARE_BANK + ShiftWord
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    lda NextCarriedBits
    sta CarriedBits
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Copies a line from the last word to the first, shifted.
.proc CopyShiftedBackward
    ldy LastSource
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex
.if ROM_VERSION = 3
    ldx PixelShift
.endif

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ora KeptBits
    ldy TargetIndex
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line on (OR) from the last word to the first, shifted.
.proc OrShiftedBackward
    ldy LastSource
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line over (exclusive OR) from the last word to the first, shifted.
.proc ExclusiveOrShiftedBackward
    ldy LastSource
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line off (bit clear) from the last word to the first, shifted.
.proc BitClearShiftedBackward
    ldy LastSource
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    lda SourceBits
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftWordBy
.else
    jsl FIRMWARE_BANK + ShiftWord
.endif
    sta CarriedBits
    ldy SourceIndex
    lda [SourceLine],y
    sta SourceBits
    dey
    dey
    sty SourceIndex
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ShiftCarryBy
.else
    jsl FIRMWARE_BANK + ShiftCarry
.endif
    ora CarriedBits
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Copies a line, where the source and the image have the pixels at the same places.
.proc CopyStraightForward
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ora KeptBits
    ldy TargetIndex
    bmi WordDone
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line on (OR), where the source and the image have the pixels at the same places.
.proc OrStraightForward
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    ora (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line over (exclusive OR), where the source and the image have the pixels at the same places.
.proc ExclusiveOrStraightForward
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    eor (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Turns the bits of a line off (bit clear), where the source and the image have the pixels at the same places.
.proc BitClearStraightForward
    ldy FirstTarget
    sty TargetIndex
    ldx FirstSource
    stx SourceIndex
    cpy #0
    bmi Masked

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits

    ;; A part of the word may change. The first word can be the one before the line, which is not written.
    Masked:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    bmi WordDone
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    iny
    iny
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    sty TargetIndex
    cpy LastTarget
    bcc NextWord
    beq NextWord
    rtl
.endproc

;; Copies a line from the last word to the first, where the source and the image have the pixels at the same places.
.proc CopyStraightBackward
    ldy LastSource
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ora KeptBits
    ldy TargetIndex
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line on (OR) from the last word to the first, where the source and the image have the pixels at
;; the same places.
.proc OrStraightBackward
    ldy LastSource
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    ora (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line over (exclusive OR) from the last word to the first, where the source and the image have
;; the pixels at the same places.
.proc ExclusiveOrStraightBackward
    ldy LastSource
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Turns the bits of a line off (bit clear) from the last word to the first, where the source and the image have the
;; pixels at the same places.
.proc BitClearStraightBackward
    ldy LastSource
    sty SourceIndex
    ldy LastTarget
    sty TargetIndex

    ;; Looks at the mask of a word.
    NextWord:
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveMasked
    eor #$FFFF

    ;; Has the source's word.
    HaveMasked:
    and MaskBits
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y
    bra WordDone

    ;; All the bits of the word may change.
    Whole:
    ldy SourceIndex
    lda [SourceLine],y
    dey
    dey
    sty SourceIndex
    bvc HaveWhole
    eor #$FFFF

    ;; Has the source's word.
    HaveWhole:
    ldy TargetIndex
    eor #$FFFF
    and (TargetLine),y
    sta (TargetLine),y

    ;; Goes on to the word before.
    WordDone:
    dey
    dey
    bmi Done
    sty TargetIndex
    cpy FirstTarget
    bcs NextWord

    ;; Returns.
    Done:
    rtl
.endproc

;; Copies a line in the same mode of pixels, when the clip is a rectangle and the image is the screen. The first word
;; and the last one have their masks, and <CopyWordsForward> copies the words between them.
.proc CopyFastForward
    ldy FirstTarget
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    ldy FirstSource
    lda [SourceLine],y
    and MaskBits
    ora KeptBits
    ldy FirstTarget
    sta (TargetLine),y
    bra CopyMiddle

    ;; All of the first word changes.
    Whole:
    ldy FirstSource
    lda [SourceLine],y
    ldy FirstTarget
    sta (TargetLine),y

    ;; Finds the place in <CopyWordsForward> for the count of words, and X and Y for its last word.
    CopyMiddle:
    lda SourceLine
    clc
    adc FirstSource
    sec
    sbc #SCREEN_ROW_BYTES
    clc
    adc TargetSpan
    tax
    lda TargetLine
    clc
    adc FirstTarget
    sec
    sbc #SCREEN_ROW_BYTES
    clc
    adc TargetSpan
    tay

    ; <CopyWordsForward> returns to <CopyLastWord>.
    phk
    pea CopyLastWord - 1

    ; Each word takes six bytes of code.
    lda TargetSpan
    dec a
    dec a
    pha
    asl a
    adc 1,s
    eor #$FFFF
    inc a
    clc
    adc #CopyWordsForward::Finish - 1
    sta 1,s
    rts
.endproc

;; Copies the last word of the line, after <CopyFastForward>.
.proc CopyLastWord
    ldy LastTarget
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    ldy LastSource
    lda [SourceLine],y
    and MaskBits
    ora KeptBits
    ldy LastTarget
    sta (TargetLine),y
    rtl

    ;; All of the word changes.
    Whole:
    ldy LastSource
    lda [SourceLine],y
    ldy LastTarget
    sta (TargetLine),y
    rtl
.endproc

;; Copies up to 79 words, the last ones of the list. <CopyFastForward> goes to the place for its count.
;; In: X = the source's address, Y = the image's address
.proc CopyWordsForward
    .repeat 79, Word
    lda a:2 * Word + 2,x
    sta a:2 * Word + 2,y
    .endrepeat

    ;; Returns.
    Finish:
    rtl
.endproc

;; The same from the last word to the first.
.proc CopyFastBackward
    ldy LastTarget
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    ldy LastSource
    lda [SourceLine],y
    and MaskBits
    ora KeptBits
    ldy LastTarget
    sta (TargetLine),y
    bra CopyMiddle

    ;; All of the last word changes.
    Whole:
    ldy LastSource
    lda [SourceLine],y
    ldy LastTarget
    sta (TargetLine),y

    ;; Finds the place in <CopyWordsBackward> for the count of words.
    CopyMiddle:
    lda SourceLine
    clc
    adc LastSource
    sec
    sbc TargetSpan
    tax
    lda TargetLine
    clc
    adc LastTarget
    sec
    sbc TargetSpan
    tay

    ; <CopyWordsBackward> returns to <CopyFirstWord>.
    phk
    pea CopyFirstWord - 1
    lda TargetSpan
    dec a
    dec a
    pha
    asl a
    adc 1,s
    eor #$FFFF
    inc a
    clc
    adc #CopyWordsBackward::Finish - 1
    sta 1,s
    rts
.endproc

;; Copies the first word of the line, after <CopyFastBackward>.
.proc CopyFirstWord
    ldy FirstTarget
    lda [PixelMask],y
    cmp #$FFFF
    beq Whole
    sta MaskBits
    eor #$FFFF
    and (TargetLine),y
    sta KeptBits
    ldy FirstSource
    lda [SourceLine],y
    and MaskBits
    ora KeptBits
    ldy FirstTarget
    sta (TargetLine),y
    rtl

    ;; All of the word changes.
    Whole:
    ldy FirstSource
    lda [SourceLine],y
    ldy FirstTarget
    sta (TargetLine),y
    rtl
.endproc

;; Copies up to 79 words, the first ones of a line, from the last to the first.
;; In: X = the source's address, Y = the image's address
.proc CopyWordsBackward
    .repeat 79, Word
    lda a:158 - 2 * Word,x
    sta a:158 - 2 * Word,y
    .endrepeat

    ;; Returns.
    Finish:
    rtl
.endproc
