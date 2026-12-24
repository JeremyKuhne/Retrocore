; retrocore: style=strict
;; The drawing of QuickDraw II's regions in ROM 00 ($4712-$49F6): the calls, and a routine for each verb. ROM 01 has one
;; for all.

;; FrameRgn: draws the frame of a region with the pen, inside of the region.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRgn
    StartQuickDrawCall 4
    jsr TakeRegion
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; PaintRgn: fills a region with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRgn
    StartQuickDrawCall 4
    jsr TakeRegion
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; EraseRgn: fills a region with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRgn
    StartQuickDrawCall 4
    jsr TakeRegion
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; InvertRgn: turns the pixels of a region over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRgn
    StartQuickDrawCall 4
    jsr TakeRegion
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; FillRgn: fills a region with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillRgn
    ;; The address of the pattern.
    Pattern = $09

    ;; The handle of the region.
    Region = $0D

    StartQuickDrawCall 8
    jsl ReadPatternVector
    lda Region,s
    sta Pattern,s
    lda Region + 2,s
    sta Pattern + 2,s
    jsr TakeRegion
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Copies the handle of the caller's region to <RegionC>.
;; In: 11,s = the handle of the region
.proc TakeRegion
    ;; The handle of the region.
    Region = $0B

    lda Region,s
    sta RegionC
    lda Region + 2,s
    sta RegionC + 2
    rts
.endproc

;; Goes to the standard procedure of regions: the vector or the program's own, whose address goes on the stack under
;; the bank.
;; In: X = the verb
.proc CallRegion
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdRgnVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #28
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws a region, through <StdRgnVector>.
;;
;; A bug of Apple's: with a region open, a frame should add its points to it. But the points come from <RegionA>,
;; which has what an earlier call left there, and this region is <RegionC>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
.proc StdRgn
    lda #SHAPE_REGION
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    lda Verb
    bne NotFrame
    jsr FindOpenRegion
    bcc FrameRegion
    jsl AddRegionToRegionVector
    bcc FrameRegion
    rtl

    ;; Fills the region.
    NotFrame:
    dec a
    asl a
    tax
    jmp (RegionFills,x)
.endproc

;; The routine that fills a region for each verb after the frame.
RegionFills:
    .word PaintRegion, EraseRegion, InvertRegion, FillRegion

;; Fills a region with the pen's pattern, through <PaintRegionVector>.
;; Out: A = 0, carry = clear
.proc PaintRegion
    jsr ReturnIfPenHidden
    jsr LockRegionC
    jsl PreparePenVector
    jsl LockPortRegionsVector
    jsr ReadRegionBounds
    jsl ClipDrawBoundsVector
    bcs Done
    jsr CopyClippedToShape
    jsl ShieldCursorVector
    jsl FIRMWARE_BANK + DrawRegionLines
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    jsr UnlockRegionC
    lda #0
    clc
    rtl
.endproc

;; Draws the frame of a region: a rectangle's like <FrameRectangle>, and else the region without its inner part,
;; through <FrameRegionVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
.proc FrameRegion
    ;; The handle of a copy of the region without the frame, and then of the frame.
    Inner = $03

    ;; The handle of the region.
    Whole = $07

    ;; The width of the pen.
    PenAcross = $0B

    ;; The height of the pen.
    PenDown = $0D

    jsr ReturnIfPenHidden
    jsr LockRegionC
    lda [RegionCData]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
    ldy #REGION_TOP
    lda [RegionCData],y
    sta ShapeTop
    iny
    iny
    lda [RegionCData],y
    sta ShapeLeft
    iny
    iny
    lda [RegionCData],y
    sta ShapeBottom
    iny
    iny
    lda [RegionCData],y
    sta ShapeRight
    jsr UnlockRegionC
    jml FrameRectangleVector

    ;; The region is not a rectangle.
    HasLines:
    ; The pen's height and width, the region, and the new region stay on the stack, and become the direct page.
    jsr UnlockRegionC
    ldy #PORT_PEN_SIZE
    lda [Port],y
    pha
    iny
    iny
    lda [Port],y
    pha
    pei (RegionC + 2)
    pei (RegionC)
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    phd
    tsc
    tcd
    pei (Whole + 2)
    pei (Whole)
    pei (Inner + 2)
    pei (Inner)
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    pei (Inner + 2)
    pei (Inner)
    pei (PenAcross)
    pei (PenDown)
    ldx #TOOL_INSET_RGN
    jsl ToolDispatcher
    pei (Whole + 2)
    pei (Whole)
    pei (Inner + 2)
    pei (Inner)
    pei (Inner + 2)
    pei (Inner)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    lda Inner
    ldx Inner + 2
    pld
    ply
    ply
    ply
    ply
    ply
    ply
    sta RegionC
    stx RegionC + 2
    jsl FIRMWARE_BANK + PaintRegion
    pei (RegionC + 2)
    pei (RegionC)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    lda #0
    clc
    rtl
.endproc

;; Fills a region with the background's pattern, through <EraseRegionVector>.
;; Out: A = 0, carry = clear
.proc EraseRegion
    jsr ReturnIfPenHidden
    jsr LockRegionC
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsr ReadRegionBounds
    jsl ClipDrawBoundsVector
    bcs Done
    jsr CopyClippedToShape
    jsl PrepareBackPatternVector
    jsl PreparePenMaskVector
    lda #MODE_COPY
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FIRMWARE_BANK + DrawRegionLines
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    jsr UnlockRegionC
    lda #0
    clc
    rtl
.endproc

;; Turns the pixels of a region over, with a pattern of ones and exclusive OR, through <InvertRegionVector>.
;; Out: A = 0, carry = clear
.proc InvertRegion
    jsr ReturnIfPenHidden
    jsr LockRegionC
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsr ReadRegionBounds
    jsl ClipDrawBoundsVector
    bcs Done
    jsr CopyClippedToShape
    lda #$FFFF
    ldx #QUICKDRAW_PAGE_1

    ;; Sets a word of the pattern.
    NextWord:
    sta <PatternWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    jsl PreparePenMaskVector
    lda #MODE_EXCLUSIVE_OR
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FIRMWARE_BANK + DrawRegionLines
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    jsr UnlockRegionC
    lda #0
    clc
    rtl
.endproc

;; Fills a region with the pattern in <PatternWork>, through <FillRegionVector>.
;; Out: A = 0, carry = clear
.proc FillRegion
    jsr ReturnIfPenHidden
    jsr LockRegionC
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsr ReadRegionBounds
    jsl ClipDrawBoundsVector
    bcs Done
    jsr CopyClippedToShape
    lda BoundsLeft
    and #7
    tay
    jsl ShiftPatternVector
    jsl PreparePenMaskVector
    lda #MODE_COPY
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FIRMWARE_BANK + DrawRegionLines
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    jsr UnlockRegionC
    lda #0
    clc
    rtl
.endproc

;; Draws the lines of a shape in a region, clipped by the port's regions.
.proc DrawRegionLines
    phb

    ; The scans of the three regions, the routine for the mode, the edges, and the first line.
    jsl StartThreeScansVector
    jsl ChooseSlabVector
    jsl FindEdgesVector
    FindFirstOffset

    ;; Draws a line.
    NextLine:
    clc
    adc LinePlace
    sta LinePlace
    PickPattern
    jsl NextThreeScansVector
    jsl DrawSlabVector
    lda LineNumber
    inc a
    cmp ShapeBottom
    bpl Done
    sta LineNumber
    lda PortRowBytes
    bra NextLine

    ;; Has all lines.
    Done:
    plb
    rtl
.endproc
