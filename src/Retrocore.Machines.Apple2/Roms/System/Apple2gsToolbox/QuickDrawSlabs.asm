; retrocore: style=strict
;; The drawing of a line of a shape for each mode of the pen, and what they share ($1E7D-$224A). A line goes from
;; <FirstByte> to <LastByte>, a word at a time.

.if ROM_VERSION = 3
.include "QuickDrawLinesRom03.asm"
.else
;; Copies the pattern, where the mask of the clip and the pen's mask let it.
.proc DrawCopyMasked
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and [PixelMask],y
    and LineMask,x
    sta NewBits
    eor #$FFFF
    and (LinePlace),y
    sta OldBits
    lda NewBits
    and LinePattern,x
    ora OldBits
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda LineMask,x
    and [PixelMask],y
    cmp #$FFFF
    beq Whole
    eor #$FFFF
    and (LinePlace),y
    sta OldBits
    lda [PixelMask],y
    and LineMask,x
    and LinePattern,x
    ora OldBits
    sta (LinePlace),y
    bra WordDone

    ;; All the bits of the word change.
    Whole:
    lda LinePattern,x
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LineMask,x
    and LastBits
    and [PixelMask],y
    sta NewBits
    eor #$FFFF
    and (LinePlace),y
    sta OldBits
    lda NewBits
    and LinePattern,x
    ora OldBits
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern on (OR), where the mask of the clip and the pen's mask let it.
.proc DrawOrMasked
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda [PixelMask],y
    and LineMask,x
    and LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern over (exclusive OR), where the mask of the clip and the pen's mask let it.
.proc DrawExclusiveOrMasked
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern off (bit clear), where the mask of the clip and the pen's mask let it.
.proc DrawBitClearMasked
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and [PixelMask],y
    and LineMask,x
    and LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Copies the pattern. The clip is a rectangle, and the pen has all of its mask.
.proc DrawCopy
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    sta NewBits
    eor #$FFFF
    and (LinePlace),y
    sta OldBits
    lda NewBits
    and LinePattern,x
    ora OldBits
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda LinePattern,x
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    eor #$FFFF
    and (LinePlace),y
    sta OldBits
    lda LastBits
    and LinePattern,x
    ora OldBits
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern on (OR). The clip is a rectangle, and the pen has all of its mask.
.proc DrawOr
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and LinePattern,x
    ora (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern over (exclusive OR). The clip is a rectangle, and the pen has all of its mask.
.proc DrawExclusiveOr
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and LinePattern,x
    eor (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc

;; Turns the bits of the pattern off (bit clear). The clip is a rectangle, and the pen has all of its mask.
.proc DrawBitClear
    ldy FirstByte
    tya
    and PatternStep
    tax
    lda FirstBits
    cpy LastByte
    bcc OnlyOrFirst
    and LastBits

    ;; The first word. When it is the last one too, both edges count.
    OnlyOrFirst:
    and LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y
    bra WordDone

    ;; A whole word.
    NextWord:
    tya
    and PatternStep
    tax
    lda LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy LastByte
    bcc NextWord
    bne Done
    tya
    and PatternStep
    tax
    lda LastBits
    and LinePattern,x
    eor #$FFFF
    and (LinePlace),y
    sta (LinePlace),y

    ;; Returns, after the last word if there is one.
    Done:
    rtl
.endproc
.endif

;; Sets the first of <QuickDrawVectors> for the pen's mode, through <ChooseSlabVector>: with masks for a clip that is
;; not a rectangle, or a pen's mask that is not all of its bits.
;; Out: in ROM 03, carry = set for the routines with masks, and clear for the others
.proc ChooseSlab
    lda DrawingMode
    and #$7F
    asl a
    asl a
    tax
    lda RegionsClip
    bne Masked
.if ROM_VERSION = 3
    ldy #PORT_PEN_MASK
    lda [Port],y
    ldy #PORT_PEN_MASK + 2
    and [Port],y
    ldy #PORT_PEN_MASK + 4
    and [Port],y
    ldy #PORT_PEN_MASK + 6
    and [Port],y
    inc a
    beq NotMasked

    ;; Has the routines with masks.
    Masked:
    lda l:FIRMWARE_BANK + SlabJumps,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + SlabJumps + 2,x
    sta DrawSlabVector + 2
    sec
    rtl

    ;; Has those without.
    NotMasked:
    lda l:FIRMWARE_BANK + SlabJumps + 16,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + SlabJumps + 18,x
    sta DrawSlabVector + 2
    clc
    rtl
.else
    ldy #PORT_PEN_MASK

    ;; Looks at the pen's mask.
    NextMaskWord:
    lda [Port],y
    cmp #$FFFF
    bne Masked
    iny
    iny
    cpy #PORT_PEN_HIDDEN
    bcc NextMaskWord
    lda l:FIRMWARE_BANK + SlabJumps + 16,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + SlabJumps + 18,x
    sta DrawSlabVector + 2
    rtl

    ;; Takes the routines with masks.
    Masked:
    lda l:FIRMWARE_BANK + SlabJumps,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + SlabJumps + 2,x
    sta DrawSlabVector + 2
    rtl
.endif
.endproc

;; The jumps of <ChooseSlab>, with masks and then without: copy, OR, exclusive OR and bit clear.
SlabJumps:
    jml FIRMWARE_BANK + DrawCopyMasked
    jml FIRMWARE_BANK + DrawOrMasked
    jml FIRMWARE_BANK + DrawExclusiveOrMasked
    jml FIRMWARE_BANK + DrawBitClearMasked
    jml FIRMWARE_BANK + DrawCopy
    jml FIRMWARE_BANK + DrawOr
    jml FIRMWARE_BANK + DrawExclusiveOr
    jml FIRMWARE_BANK + DrawBitClear

;; Gets the port, the pen's pattern, its mask and its mode ready for a line or a rectangle's frame, through
;; <PreparePenVector>.
.proc PreparePen
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST | PORT_PEN_READY | PORT_MASK_READY | PORT_HEAD_READY
    cmp #PORT_FAST | PORT_PEN_READY | PORT_MASK_READY | PORT_HEAD_READY
    beq HavePen
.endif
    jsl CopyPortHeadVector
    jsl PreparePenPatternVector
    jsl PreparePenMaskVector
.if ROM_VERSION = 3

    ;; The pen is ready.
    HavePen:
.endif
    ldy #PORT_PEN_MODE
    lda [Port],y
    sta DrawingMode
    rtl
.endproc

;; Finds the first and the last word of a line from <ShapeLeft> to <ShapeRight>, and their bits, through
;; <FindEdgesVector>.
.proc FindEdges
    bit MasterScb - 1
    bmi Wide
.if ROM_VERSION != 3
    lda #2

    ; The pattern has two words a line.
    sta PatternStep
.endif
    lda ShapeLeft
    sec
    sbc BoundsLeft
    tay
    and #3
    asl a
    asl a
    tax
    tya
    lsr a
    and #$FFFE
    sta FirstByte
    lda l:FIRMWARE_BANK + FirstEdges,x
    sta FirstBits
    lda ShapeRight
.if ROM_VERSION = 3
    clc
    sbc BoundsLeft
.else
    sec
    sbc BoundsLeft
    dec a
.endif
    tay
    and #3
    asl a
    asl a
    tax
    tya
    lsr a
    and #$FFFE
    sta LastByte
    lda l:FIRMWARE_BANK + LastEdges + 2,x
    sta LastBits
    rtl

    ;; A pixel has two bits, so a word has eight.
    Wide:
.if ROM_VERSION != 3
    stz PatternStep
.endif
    lda ShapeLeft
    sec
    sbc BoundsLeft
    tay
    and #7
    asl a
    tax
    tya
    lsr a
    lsr a
    and #$FFFE
    sta FirstByte
    lda l:FIRMWARE_BANK + FirstEdges,x
    sta FirstBits
    lda ShapeRight
.if ROM_VERSION = 3
    clc
    sbc BoundsLeft
.else
    sec
    sbc BoundsLeft
    dec a
.endif
    tay
    and #7
    asl a
    tax
    tya
    lsr a
    lsr a
    and #$FFFE
    sta LastByte
    lda l:FIRMWARE_BANK + LastEdges,x
    sta LastBits
    rtl
.endproc

;; The bits of a word from a pixel on to the right, for 640 pixels a line, as bytes. Every other one is for 320.
FirstEdges:
    .byte $FF, $FF, $3F, $FF, $0F, $FF, $03, $FF, $00, $FF, $00, $3F, $00, $0F, $00, $03

;; The bits of a word up to a pixel.
LastEdges:
    .byte $C0, $00, $F0, $00, $FC, $00, $FF, $00, $FF, $C0, $FF, $F0, $FF, $FC, $FF, $FF

.if ROM_VERSION != 0
;; Draws a shape with the verb: finds the clip and the pattern, and fills it.
;; Out: A = 0 or the error, carry = set for an error
.proc DrawShape
    jsr ReturnIfPenHidden
    jsl CopyPortHeadVector

    ;; Locks the port's regions. Its head is in the direct page.
    HavePortHead:
    jsl LockPortRegionsVector
    bit Shape - 1
    bpl UseEdges
    jsr LockRegionC
    jsr ReadRegionBounds
    jsl ClipDrawBoundsVector
    bra HaveClip

    ;; The clip and the four edges of the shape.
    UseEdges:
    jsl ClipShapeVector

    ;; Has the part that shows, if there is one.
    HaveClip:
    bcs Finish
    bit Shape - 1
    bvs ReadyPattern
    jsr CopyClippedToShape

    ;; Calls the verb's routine, which gives the mode.
    ReadyPattern:
    lda Verb
    asl a
    tax
    jsr (VerbRoutines,x)
    sta DrawingMode
    jsl PreparePenMaskVector
    jsl ShieldCursorVector
    jsl FIRMWARE_BANK + DrawWithScans
    jsl UnshieldCursorVector

    ;; Unlocks the regions.
    Finish:
    jsl UnlockClippingRegionsVector
    bit Shape - 1
    bpl Done
    jsr UnlockRegionC

    ;; There is no error.
    Done:
    lda #0
    clc
    rtl
.endproc

;; The routine that finds the pattern and the mode of each verb.
VerbRoutines:
    .word UsePenPattern, UsePenPattern, UseBackground, UseInversion, UseFillPattern

;; Has the pen's pattern and mode for framing and painting.
;; Out: A = the mode
.proc UsePenPattern
    jsl PreparePenPatternVector
    ldy #PORT_PEN_MODE
    lda [Port],y
    rts
.endproc

;; Has the background's pattern for erasing.
;; Out: A = the mode copy
.proc UseBackground
    jsl PrepareBackPatternVector
    lda #MODE_COPY
    rts
.endproc

;; Has a pattern with all bits 1 for turning over.
;; Out: A = the mode exclusive OR
.proc UseInversion
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    bpl FillWork
    tay
    and #PORT_INVERSION_READY
    bne Ready
    tya
    and #$FFFF - PORT_PATTERN_BITS
    ora #PORT_INVERSION_READY | PORT_PATTERN_PLAIN
    sta <PortKnown,x

    ;; Fills the pattern.
    FillWork:
.endif
    lda #$FFFF
    ldx #QUICKDRAW_PAGE_1

    ;; Sets a word of the pattern.
    NextWord:
    sta <PatternWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
.if ROM_VERSION = 3

    ;; It is ready.
    Ready:
.endif
    lda #MODE_EXCLUSIVE_OR
    rts
.endproc

;; Has the caller's pattern for filling.
;; Out: A = the mode copy
.proc UseFillPattern
    lda BoundsLeft
    and #7
    tay
    jsl ShiftPatternVector
    lda #MODE_COPY
    rts
.endproc

;; Draws the lines of the shape: a region with the scans, a round shape line by line, or a box.
.proc DrawWithScans
    bit Shape - 1
    bmi IsRegion
    bvs IsRound
    jml FillShapeVector

    ;; A region or a polygon.
    IsRegion:
    jml FIRMWARE_BANK + DrawRegionLines

    ;; An oval, a rounded rectangle or an arc.
    IsRound:
    jml FillArcShapeVector
.endproc
.endif
