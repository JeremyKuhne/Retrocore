; retrocore: style=strict
;; Regions: their calls, their drawing, and their masks ($424A-$523A). A region has its size, its rectangle, and the
;; lines where it changes, each with the columns where it changes from the line above.

.if ROM_VERSION != 1
;; The addresses of the screen's lines in its bank, for <GetAddress> and the cursor.
ScreenLines:
    .repeat SCREEN_LINES, line
    .word (Screen & $FFFF) + line * 160
    .endrepeat
.endif

.if ROM_VERSION = 0
.include "QuickDrawRegionDrawingRom00.asm"
.else
;; FrameRgn: draws the frame of a region with the pen, inside of the region.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRgn
    ldx #VERB_FRAME
    bra InvertRgn::HaveVerb
.endproc

;; PaintRgn: fills a region with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRgn
    ldx #VERB_PAINT
    bra InvertRgn::HaveVerb
.endproc

;; EraseRgn: fills a region with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRgn
    ldx #VERB_ERASE
    bra InvertRgn::HaveVerb
.endproc

;; InvertRgn: turns the pixels of a region over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRgn
    ;; The handle of the region.
    Region = $09

    ldx #VERB_INVERT

    ;; Draws the caller's region with the verb.
    HaveVerb:
    jsr StartCall
    lda Region,s
    sta RegionC
    lda Region + 2,s
    sta RegionC + 2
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

    jsr StartCall
    jsl ReadPatternVector
    lda Region,s
    sta RegionC
    lda Region + 2,s
    sta RegionC + 2
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRegion
    tax
    jmp ReturnBusy8::PullPageWithError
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
    sta Shape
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
.if ROM_VERSION = 3
    ; A region that is a rectangle is filled as one.
    jsr LockRegionC
    lda [RegionCData]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
    ldy #REGION_TOP
    lda [RegionCData],y
    sta ShapeTop
    ldy #REGION_LEFT
    lda [RegionCData],y
    sta ShapeLeft
    ldy #REGION_BOTTOM
    lda [RegionCData],y
    sta ShapeBottom
    ldy #REGION_RIGHT
    lda [RegionCData],y
    sta ShapeRight
    jsr UnlockRegionC
    lda #SHAPE_RECTANGLE
    sta Shape

    ;; It is locked again when it is drawn.
    HasLines:
.endif
    jmp DrawShape
.endproc

;; Fills a region, through <PaintRegionVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
.proc FillOneRegion
    lda #SHAPE_REGION
    sta Shape
.if ROM_VERSION = 3
    bra StdRgn::NotFrame
.else
    jmp DrawShape
.endif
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
    jsl FIRMWARE_BANK + FillOneRegion
    pei (RegionC + 2)
    pei (RegionC)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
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
    jsr FindFirstLine

    ;; Draws a line.
    NextLine:
    jsr PickPatternLine
    jsl NextThreeScansVector
    jsl DrawSlabVector
    lda LineNumber
    inc a
    cmp ShapeBottom
    bpl Done
    sta LineNumber
    jsr NextImageLine
    bra NextLine

    ;; Has all lines.
    Done:
    plb
    rtl
.endproc
.endif

;; Copies the rectangle of the third region to <DrawTop>.
.proc ReadRegionBounds
    ldy #REGION_TOP
    ldx #DrawTop

    ;; Copies a word.
    NextWord:
    lda [RegionCData],y
    sta DrawTop,x
    iny
    iny
    inx
    inx
    cpy #REGION_TOP + 8
    bcc NextWord
    rts
.endproc

;; NewRgn: makes a region, which is empty.
;; Out: A = 0 or the error, carry = set for an error
.proc NewRgn
    ;; The handle of the region.
    NewRegion = $09

    StartQuickDrawCall 0
.if ROM_VERSION = 0
    PushRoom
    pea 0
    pea REGION_RECTANGLE_SIZE
    pei (QuickDrawOwner)
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcs NoMemory
    pla
    sta RegionA

    ; The handle's high word is still on the stack.
    sta NewRegion + 2,s
    pla
    sta RegionA + 2
.else
    lda #REGION_RECTANGLE_SIZE
    ldx QuickDrawOwner
    ldy #0
    jsr MakeHandle
    bcs Finish
    stx RegionA
    sty RegionA + 2
    txa
    sta NewRegion,s
    tya
.endif
    sta NewRegion + 2,s
    jsr LockRegionA
    lda #REGION_RECTANGLE_SIZE
    sta [RegionAData]
    jsr ClearRegionBounds
    jsr UnlockRegionA
.if ROM_VERSION = 0
    jmp ReturnBusy0::PullPage

    ;; There is no memory for it.
    NoMemory:
    plx
    plx
.else
    lda #0
.endif

    ;; Ends the call.
    Finish:
    tax
    jmp ReturnBusy0::PullPageWithError
.endproc

;; DisposeRgn: disposes of the memory of a region.
;; Out: A = 0 or the error, carry = set for an error
.proc DisposeRgn
    ;; The handle of the region.
    Region = $09

    StartQuickDrawCall 4
    lda Region,s
    tax
    lda Region + 2,s
    pha
    phx
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; SetEmptyRgn: makes a region empty.
;; Out: A = 0 or the error, carry = set for an error
.proc SetEmptyRgn
    ;; The handle of the region.
    Region = $09

    StartQuickDrawCall 4
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    beq HaveSize
    jsr SizeRegionA
    bcs Failed

    ;; Clears its rectangle.
    HaveSize:
    jsr ClearRegionBounds
    jsr UnlockRegionA
    jmp ReturnBusy4::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; Clears the rectangle of the first region.
.proc ClearRegionBounds
    ldy #REGION_TOP
    lda #0

    ;; Clears a word.
    NextWord:
    sta [RegionAData],y
    iny
    iny
    cpy #REGION_TOP + 8
    bcc NextWord
    rts
.endproc

;; SetRectRgn: makes a region a rectangle, from four coordinates.
;; Out: A = 0 or the error, carry = set for an error
.proc SetRectRgn
    ;; The line below the rectangle.
    NewBottom = $09

    ;; The column right of it.
    NewRight = $0B

    ;; Its top.
    NewTop = $0D

    ;; Its left edge.
    NewLeft = $0F

    ;; The handle of the region.
    Region = $11

    StartQuickDrawCall 12
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    beq HaveSize
    jsr SizeRegionA
    bcs Failed

    ;; Sets the rectangle.
    HaveSize:
    ldy #REGION_TOP
    lda NewTop,s
    sta [RegionAData],y
    iny
    iny
    lda NewLeft,s
    sta [RegionAData],y
    iny
    iny
    lda NewBottom,s
    sta [RegionAData],y
    iny
    iny
    lda NewRight,s
    sta [RegionAData],y
    jsr CheckRegionBounds
    jsr UnlockRegionA
    jmp ReturnBusy12::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy12::PullPageWithError
.endproc

;; Makes the first region empty when its rectangle has no line or no column.
.proc CheckRegionBounds
    ldy #REGION_TOP
    lda [RegionAData],y
    ldy #REGION_BOTTOM
    cmp [RegionAData],y
    bpl NoArea
    ldy #REGION_LEFT
    lda [RegionAData],y
    ldy #REGION_RIGHT
    cmp [RegionAData],y
    bpl NoArea

    ;; Returns.
    Done:
    rts

    ;; It is empty.
    NoArea:
    jsr ClearRegionBounds
    bra Done
.endproc

;; RectRgn: makes a region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc RectRgn
    ;; The address of the rectangle.
    Rectangle = $09

    ;; The handle of the region.
    Region = $0D

    StartQuickDrawCall 8
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    beq HaveSize
    jsr SizeRegionA
    bcs Failed

    ;; Copies the rectangle.
    HaveSize:
    lda Rectangle,s
    sta Work
    lda Rectangle + 2,s
    sta Work + 2
    ldy #0

    ;; Copies a word.
    NextWord:
    lda [Work],y
    iny
    iny
    sta [RegionAData],y
    cpy #8
    bcc NextWord
    jsr CheckRegionBounds
    jsr UnlockRegionA
    jmp ReturnBusy8::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; CopyRgn: copies a region to another.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyRgn
    ;; The handle of the copy.
    TargetRegion = $09

    ;; The handle of the region.
    SourceRegion = $0D

    StartQuickDrawCall 8
    lda SourceRegion,s
    sta RegionA
    lda SourceRegion + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda TargetRegion,s
    sta RegionB
    lda TargetRegion + 2,s
    sta RegionB + 2
    jsr LockRegionB
    lda [RegionAData]
    cmp [RegionBData]
    beq HaveSize
    jsr SizeRegionB
    bcs Failed

    ;; Copies it.
    HaveSize:
.if ROM_VERSION = 3
    lda [RegionAData]
    cmp #REGION_RECTANGLE_SIZE
    bne CopyBlock
    sta [RegionBData]
    ldy #REGION_TOP
    lda [RegionAData],y
    sta [RegionBData],y
    ldy #REGION_LEFT
    lda [RegionAData],y
    sta [RegionBData],y
    ldy #REGION_BOTTOM
    lda [RegionAData],y
    sta [RegionBData],y
    ldy #REGION_RIGHT
    lda [RegionAData],y
    sta [RegionBData],y
    bra Copied

    ;; It has lines.
    CopyBlock:
.endif
    pei (RegionAData + 2)
    pei (RegionAData)
    pei (RegionBData + 2)
    pei (RegionBData)
    pea 0
    lda [RegionAData]
    pha
.if ROM_VERSION = 3
    pea MOVE_BLOCK_UP
    jsl MoveInfoVector

    ;; Has the copy.
    Copied:
.else
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
.endif
    jsr UnlockRegionA
    jsr UnlockRegionB
    jmp ReturnBusy8::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; EqualRgn: whether two regions are the same.
;; Out: A = 0, carry = clear
.proc EqualRgn
    ;; The handle of the one region.
    Second = $09

    ;; The handle of the other.
    First = $0D

    ;; $FFFF when they are, or 0.
    AreEqual = $11

    StartQuickDrawCall 8
    lda Second,s
    sta RegionA
    lda Second + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda First,s
    sta RegionB
    lda First + 2,s
    sta RegionB + 2
    jsr LockRegionB
    lda [RegionAData]
    cmp [RegionBData]
    bne Differ
    tay
    dey
    dey

    ;; Compares a word, from the end.
    NextWord:
    lda [RegionAData],y
    cmp [RegionBData],y
    bne Differ
    dey
    dey
    bne NextWord
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta AreEqual,s
    jsr UnlockRegionA
    jsr UnlockRegionB
    jmp ReturnBusy8::PullPage

    ;; They are not.
    Differ:
    lda #0
    bra SetResult
.endproc

;; EmptyRgn: whether a region is empty.
;; Out: A = 0, carry = clear
.proc EmptyRgn
    ;; The handle of the region.
    Region = $09

    ;; $FFFF when it is, or 0.
    IsEmpty = $0D

    StartQuickDrawCall 4
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    jsr LockRegionA
    lda [RegionAData]
    cmp #REGION_RECTANGLE_SIZE
    bne NotEmpty
    ldy #REGION_TOP
    lda [RegionAData],y
    ldy #REGION_BOTTOM
    cmp [RegionAData],y
    bpl Empty
    ldy #REGION_LEFT
    lda [RegionAData],y
    ldy #REGION_RIGHT
    cmp [RegionAData],y
    bmi NotEmpty

    ;; It is.
    Empty:
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta IsEmpty,s
    jsr UnlockRegionA
    jmp ReturnBusy4::PullPage

    ;; It is not.
    NotEmpty:
    lda #0
    bra SetResult
.endproc

;; Locks a handle.
;; In: A = its low word, X = its high word
;; Out: A = the low word of the address, X = the high word
.proc LockHandle
    sta Work
    stx Work + 2
    ldy #HandleAttributes
    lda [Work],y
    ora #$8000
    sta [Work],y
    dey
    dey
    lda [Work],y
    tax
    lda [Work]
    rts
.endproc

;; Unlocks a handle.
;; In: A = its low word, X = its high word
.proc UnlockHandle
    sta Work
    stx Work + 2
    ldy #HandleAttributes
    lda [Work],y
    and #$7FFF
    sta [Work],y
    rts
.endproc

;; Locks the first region, and gets its address.
.proc LockRegionA
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionA],y
    ora #ATTRIBUTE_LOCKED
    sta [RegionA],y
    lda [RegionA]
    sta RegionAData
    ldy #2
    lda [RegionA],y
    sta RegionAData + 2
.else
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
.endif
    rts
.endproc

;; Unlocks the first region.
.proc UnlockRegionA
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionA],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RegionA],y
    rts
.else
    ldx #80
    jmp UnlockRegion
.endif
.endproc

;; Locks the second region, and gets its address.
.proc LockRegionB
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionB],y
    ora #ATTRIBUTE_LOCKED
    sta [RegionB],y
    lda [RegionB]
    sta RegionBData
    ldy #2
    lda [RegionB],y
    sta RegionBData + 2
.else
    ldx #RegionB
    jsr LockRegion
    sta RegionBData
    stx RegionBData + 2
.endif
    rts
.endproc

;; Unlocks the second region.
.proc UnlockRegionB
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionB],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RegionB],y
    rts
.else
    ldx #96
    jmp UnlockRegion
.endif
.endproc

;; Locks the third region, and gets its address.
.proc LockRegionC
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionC],y
    ora #ATTRIBUTE_LOCKED
    sta [RegionC],y
    lda [RegionC]
    sta RegionCData
    ldy #2
    lda [RegionC],y
    sta RegionCData + 2
.else
    ldx #RegionC
    jsr LockRegion
    sta RegionCData
    stx RegionCData + 2
.endif
    rts
.endproc

;; Unlocks the third region.
.proc UnlockRegionC
.if ROM_VERSION = 3
    ldy #HandleAttributes
    lda [RegionC],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RegionC],y
    rts
.else
    ldx #112
    jmp UnlockRegion
.endif
.endproc

;; Gives the first region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
.proc SizeRegionA
    ldx #RegionA
    jsr SizeRegion
    bcs Done
    sta RegionAData
    stx RegionAData + 2
    lda [RegionAData]

    ;; Returns.
    Done:
    rts
.endproc

;; Gives the second region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
.proc SizeRegionB
    ldx #RegionB
    jsr SizeRegion
    bcs Done
    sta RegionBData
    stx RegionBData + 2
    lda [RegionBData]

    ;; Returns.
    Done:
    rts
.endproc

;; Gives the third region another size, and locks it again. Nothing calls it.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
.proc SizeRegionC
    ldx #RegionC
    jsr SizeRegion
    bcs Done
    sta RegionCData
    stx RegionCData + 2
    lda [RegionCData]

    ;; Returns.
    Done:
    rts
.endproc

;; Locks the handle at an offset in the direct page.
;; In: X = the offset
;; Out: A = the low word of the address, X = the high word
.proc LockRegion
    lda 0,x
    sta Work
    lda 2,x
    sta Work + 2

    ;; Locks the handle in <Work>.
    HaveHandle:
    ldy #HandleAttributes
    lda [Work],y
    ora #$8000
    sta [Work],y
    ldy #2
    lda [Work],y
    tax
    lda [Work]
    rts
.endproc

;; Unlocks the handle at an offset in the direct page.
;; In: X = the offset
.proc UnlockRegion
    lda 0,x
    sta Work
    lda 2,x
    sta Work + 2
    ldy #HandleAttributes
    lda [Work],y
    and #$7FFF
    sta [Work],y
    rts
.endproc

;; Gives the handle at an offset in the direct page another size, locks it, and writes the size to the first word of
;; the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
.proc SizeRegion
    pha
    pea 0
    pha
    jsr UnlockRegion
    pei (Work + 2)
    pei (Work)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed

    ;; Has the memory, in <Work>. The size is on the stack.
    HaveMemory:
    jsr LockRegion::HaveHandle
    sta Work
    stx Work + 2
    pla
    sta [Work]
    lda Work
    rts

    ;; Gives the error.
    Failed:
    ply
    ldx #$FFFF
    rts
.endproc

;; Makes a handle at an offset in the direct page, locks it, and writes the size to the first word of the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
.proc NewRegionMemory
    pha
    phx
.if ROM_VERSION = 0
    PushRoom
    pea 0
    pha
    pei (QuickDrawOwner)
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    ply
    sty Work
    ply
    sty Work + 2
.else
    ldx QuickDrawOwner
    ldy #0
    jsr MakeHandle
.endif
    bcs Failed
.if ROM_VERSION != 0
    stx Work
    sty Work + 2
.endif
    plx
    sty 2,x
    ldy Work
    sty 0,x
    bra SizeRegion::HaveMemory

    ;; Gives the error.
    Failed:
    ply
    ply
    rts
.endproc

;; Locks the port's regions and the memory of the masks, through <LockPortRegionsVector>.
.proc LockPortRegions
.if ROM_VERSION = 3
    ldy #PORT_CLIP_REGION
    lda [Port],y
    sta RegionA
    ldy #PORT_CLIP_REGION + 2
    lda [Port],y
    sta RegionA + 2
    ldy #PORT_VISIBLE_REGION
    lda [Port],y
    sta RegionB
    ldy #PORT_VISIBLE_REGION + 2
    lda [Port],y
    sta RegionB + 2
    ldy #HandleAttributes
    lda [RegionB],y
    ora #ATTRIBUTE_LOCKED
    sta [RegionB],y
    lda [RegionA],y
    ora #ATTRIBUTE_LOCKED
    sta [RegionA],y
    lda [RegionB]
    sta RegionBData
    ldy #2
    lda [RegionB],y
    sta RegionBData + 2
    lda [RegionA]
    sta RegionAData
    lda [RegionA],y
    sta RegionAData + 2
.else
    jsr LockClipRegion
    jsr LockVisibleRegion
.endif
    jsl PlaceScansVector
    rtl
.endproc

;; Unlocks the three regions and the memory of the masks, through <UnlockAllRegionsVector>.
.proc UnlockAllRegions
    jsr UnlockRegionC

    ;; Unlocks the port's two regions and the memory, through <UnlockPortRegionsVector>, and in ROM 00 and ROM 01
    ;; through <UnlockClippingRegionsVector> too.
    PortRegions:
    jsr UnlockRegionB

    ;; Unlocks the clipping region and the memory, through <UnlockClipRegionVector>.
    ClipRegion:
    jsr UnlockRegionA
.if ROM_VERSION = 0
    jsl UnlockMasksVector
.else
    jsl FIRMWARE_BANK + UnlockMasks
.endif
    rtl
.endproc

.if ROM_VERSION = 3
;; Unlocks the port's two regions and the memory of the masks, through <UnlockClippingRegionsVector>.
.proc UnlockClippingRegions
    ldy #HandleAttributes
    lda [RegionA],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RegionA],y
    lda [RegionB],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [RegionB],y
    lda [MaskHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [MaskHandle],y
    rtl
.endproc
.endif

;; Has the port's clipping region as the first region, and locks it.
.proc LockClipRegion
    ldy #PORT_CLIP_REGION
    lda [Port],y
    sta RegionA
    iny
    iny
    lda [Port],y
    sta RegionA + 2
.if ROM_VERSION = 3
    brl LockRegionA
.else
    jsr LockRegionA
    rts
.endif
.endproc

;; Has the port's visible region as the second region, and locks it.
.proc LockVisibleRegion
    ldy #PORT_VISIBLE_REGION
    lda [Port],y
    sta RegionB
    iny
    iny
    lda [Port],y
    sta RegionB + 2
.if ROM_VERSION = 3
    brl LockRegionB
.else
    jsr LockRegionB
    rts
.endif
.endproc

;; Locks the memory of the masks, and finds the places in it: the mask of the pixels, the masks of the three regions,
;; and their scans, through <PlaceScansVector>.
.proc PlaceScans
    lda MaskHandle
    ldx MaskHandle + 2
    jsr LockHandle
    sta PixelMask
    stx PixelMask + 2
    clc
    adc MaximumWidth
    sta MaskA
.if ROM_VERSION = 3
    bcc HaveMaskA
    inx

    ;; Has the first region's mask.
    HaveMaskA:
    stx MaskA + 2

    ; A region's mask has a bit for a pixel, which is half of a line's bytes for 640 pixels.
    tay
    lda MaximumWidth
    lsr a
    pha
    tya
    clc
    adc 1,s
    sta MaskB
    bcc HaveMaskB
    inx

    ;; The second one's.
    HaveMaskB:
    stx MaskB + 2
    clc
    adc 1,s
    sta MaskC
    bcc HaveMaskC
    inx

    ;; The third one's.
    HaveMaskC:
    stx MaskC + 2
    clc
    adc 1,s
    sta ScanA
    bcc HaveScanA
    inx

    ;; The first region's scan.
    HaveScanA:
    stx ScanA + 2
    clc
    adc #SCAN_SIZE
    sta ScanB
    bcc HaveScanB
    inx

    ;; The second one's.
    HaveScanB:
    stx ScanB + 2
    clc
    adc #SCAN_SIZE
    sta ScanC
    bcc HaveScanC
    inx

    ;; The third one's.
    HaveScanC:
    stx ScanC + 2
    pla
.else
    lda PixelMask + 2
    adc #0
    sta MaskA + 2

    ; A region's mask has a bit for a pixel, which is half of a line's bytes for 640 pixels.
    lda MaximumWidth
    lsr a
    clc
    adc MaskA
    sta MaskB
    lda MaskA + 2
    adc #0
    sta MaskB + 2
    lda MaximumWidth
    lsr a
    clc
    adc MaskB
    sta MaskC
    lda MaskB + 2
    adc #0
    sta MaskC + 2
    lda MaximumWidth
    lsr a
    clc
    adc MaskC
    sta ScanA
    lda MaskC + 2
    adc #0
    sta ScanA + 2
    lda ScanA
    clc
    adc #SCAN_SIZE
    sta ScanB
    lda ScanA + 2
    adc #0
    sta ScanB + 2
    lda ScanB
    clc
    adc #SCAN_SIZE
    sta ScanC
    lda ScanB + 2
    adc #0
    sta ScanC + 2
.endif
    rtl
.endproc

;; Unlocks the memory of the masks.
.proc UnlockMasks
    lda MaskHandle
    ldx MaskHandle + 2
    jsr UnlockHandle
    rtl
.endproc

;; Starts the scans of the three regions, through <StartThreeScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
.proc StartThreeScans
    stz RegionsClip
    lda DrawLeft
    sta ScanLeft
    lda DrawRight
    sta ScanRight
    lda BoundsLeft
    sta ScanBoundsLeft
    lda RegionAData
    sta ScanRegion
    lda RegionAData + 2
    sta ScanRegion + 2
    lda MaskA
    sta ScanMask
    lda MaskA + 2
    sta ScanMask + 2
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl StartRegionScanVector
    lda RegionBData
    sta ScanRegion
    lda RegionBData + 2
    sta ScanRegion + 2
    lda MaskB
    sta ScanMask
    lda MaskB + 2
    sta ScanMask + 2
    lda ScanB
    sta Scan
    lda ScanB + 2
    sta Scan + 2
    jsl StartRegionScanVector
    lda RegionCData
    sta ScanRegion
    lda RegionCData + 2
    sta ScanRegion + 2
    lda MaskC
    sta ScanMask
    lda MaskC + 2
    sta ScanMask + 2
    lda ScanC
    sta Scan
    lda ScanC + 2
    sta Scan + 2
    jsl StartRegionScanVector
    rtl
.endproc

.if ROM_VERSION = 3
;; Starts the scans of the three regions for a copy from the last line up.
;; In: DrawLeft, DrawRight = the part of the lines
.proc StartThreeScansUp
    stz RegionsClip
    lda DrawLeft
    sta ScanLeft
    lda DrawRight
    sta ScanRight
    lda BoundsLeft
    sta ScanBoundsLeft
    lda RegionAData
    sta ScanRegion
    lda RegionAData + 2
    sta ScanRegion + 2
    lda MaskA
    sta ScanMask
    lda MaskA + 2
    sta ScanMask + 2
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl FIRMWARE_BANK + StartRegionScanUp
    lda RegionBData
    sta ScanRegion
    lda RegionBData + 2
    sta ScanRegion + 2
    lda MaskB
    sta ScanMask
    lda MaskB + 2
    sta ScanMask + 2
    lda ScanB
    sta Scan
    lda ScanB + 2
    sta Scan + 2
    jsl FIRMWARE_BANK + StartRegionScanUp
    lda RegionCData
    sta ScanRegion
    lda RegionCData + 2
    sta ScanRegion + 2
    lda MaskC
    sta ScanMask
    lda MaskC + 2
    sta ScanMask + 2
    lda ScanC
    sta Scan
    lda ScanC + 2
    sta Scan + 2
    jsl FIRMWARE_BANK + StartRegionScanUp
    rtl
.endproc
.endif

;; Goes to the line in <LineNumber> in the three regions, and makes the mask of the pixels when one of them has
;; changed, through <NextThreeScansVector>.
.proc NextThreeScans
    stz ScansChanged
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq SecondRegion
    inc ScansChanged

    ;; The second region.
    SecondRegion:
    lda ScanB
    sta Scan
    lda ScanB + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq ThirdRegion
    inc ScansChanged

    ;; The third one.
    ThirdRegion:
    lda ScanC
    sta Scan
    lda ScanC + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq AllDone
    inc ScansChanged

    ;; Is there a change?
    AllDone:
    lda ScansChanged
    beq Done
    jsr FindMaskWords
    jsl ExpandThreeMasksVector

    ;; Returns.
    Done:
    rtl
.endproc

;; Starts the scans of the port's two regions, through <StartTwoScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
.proc StartTwoScans
    stz RegionsClip
    lda DrawLeft
    sta ScanLeft
    lda DrawRight
    sta ScanRight
    lda BoundsLeft
    sta ScanBoundsLeft
    lda RegionAData
    sta ScanRegion
    lda RegionAData + 2
    sta ScanRegion + 2
    lda MaskA
    sta ScanMask
    lda MaskA + 2
    sta ScanMask + 2
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl StartRegionScanVector
    lda RegionBData
    sta ScanRegion
    lda RegionBData + 2
    sta ScanRegion + 2
    lda MaskB
    sta ScanMask
    lda MaskB + 2
    sta ScanMask + 2
    lda ScanB
    sta Scan
    lda ScanB + 2
    sta Scan + 2
    jsl StartRegionScanVector
    rtl
.endproc

;; Goes to the line in <LineNumber> in the port's two regions, and makes the mask of the pixels when one of them has
;; changed, through <NextTwoScansVector>.
.proc NextTwoScans
    stz ScansChanged
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq SecondRegion
    inc ScansChanged

    ;; The second region.
    SecondRegion:
    lda ScanB
    sta Scan
    lda ScanB + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq AllDone
    inc ScansChanged

    ;; Is there a change?
    AllDone:
    lda ScansChanged
    beq Done
    jsr FindMaskWords
    jsl ExpandTwoMasksVector

    ;; Returns.
    Done:
    rtl
.endproc

;; Starts the scan of the first region, through <StartScanVector>.
;; In: DrawLeft, DrawRight = the part of the lines
.proc StartScan
    stz RegionsClip
    lda DrawLeft
    sta ScanLeft
    lda DrawRight
    sta ScanRight
    lda BoundsLeft
    sta ScanBoundsLeft
    lda RegionAData
    sta ScanRegion
    lda RegionAData + 2
    sta ScanRegion + 2
    lda MaskA
    sta ScanMask
    lda MaskA + 2
    sta ScanMask + 2
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl StartRegionScanVector
    rtl
.endproc

;; Goes to the line in <LineNumber> in the first region, and makes the mask of the pixels when it has changed, through
;; <NextScanVector>.
.proc NextScan
    lda ScanA
    sta Scan
    lda ScanA + 2
    sta Scan + 2
    jsl NextRegionLineVector
    beq Done
    jsr FindMaskWords
    jsl ExpandMaskVector

    ;; Returns.
    Done:
    rtl
.endproc

;; Finds the first and last words of the masks for the part of the lines.
.proc FindMaskWords
    lda ScanLeft
    sec
    sbc ScanBoundsLeft
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScanFirst
    lda ScanRight
    dec a
    sec
    sbc ScanBoundsLeft
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScanLast
    rts
.endproc

;; Starts the scan of a region, through <StartRegionScanVector>: clears its mask, and finds its first line.
;; In: ScanRegion = the region's address, Scan = the scan's, ScanMask = the mask's
.proc StartRegionScan
    ldx ScanLeft
    lda ScanRight
    jsr FindSpan
    jsr ClearScanMask
    lda [ScanRegion]
    cmp #REGION_RECTANGLE_SIZE
    beq IsRectangle
    inc RegionsClip
    lda #0
    sta [Scan]
.if ROM_VERSION = 3
    ldy #SCAN_DIRECTION
    sta [Scan],y
.endif
    lda ScanRegion
    ldy #SCAN_REGION
    sta [Scan],y
    lda ScanRegion + 2
.if ROM_VERSION = 3
    ldy #SCAN_REGION + 2
.else
    iny
    iny
.endif
    sta [Scan],y
    jsr SetScanPlace
    jsr SetScanMask
    lda #LOWEST_COORDINATE
.if ROM_VERSION = 3
    ldy #SCAN_LINE
.else
    iny
    iny
.endif
    sta [Scan],y
    ldy #REGION_TOP
    lda [ScanRegion],y
    ldy #SCAN_NEXT_LINE
    sta [Scan],y
    lda ScanLeft
.if ROM_VERSION = 3
    ldy #SCAN_LEFT
.else
    iny
    iny
.endif
    sta [Scan],y
    lda ScanRight
.if ROM_VERSION = 3
    ldy #SCAN_RIGHT
.else
    iny
    iny
.endif
    sta [Scan],y
    lda ScanBoundsLeft
.if ROM_VERSION = 3
    ldy #SCAN_BOUNDS_LEFT
.else
    iny
    iny
.endif
    sta [Scan],y
    rtl

    ;; A rectangle's mask has one span, which is there or not.
    IsRectangle:
    lda #$8000
    sta [Scan]
    lda ScanFirst
    ldy #SCAN_REGION
    sta [Scan],y
    lda ScanFirstBits
.if ROM_VERSION = 3
    ldy #SCAN_FIRST_BITS
.else
    iny
    iny
.endif
    sta [Scan],y
    lda ScanLast
.if ROM_VERSION = 3
    ldy #SCAN_PLACE
.else
    iny
    iny
.endif
    sta [Scan],y
    lda ScanLastBits
.if ROM_VERSION = 3
    ldy #SCAN_LAST_BITS
.else
    iny
    iny
.endif
    sta [Scan],y
    jsr SetScanMask
    ldy #REGION_TOP
    lda [ScanRegion],y
    ldy #SCAN_LINE
    sta [Scan],y
    ldy #REGION_BOTTOM
    lda [ScanRegion],y
    ldy #SCAN_NEXT_LINE
    sta [Scan],y
    rtl
.endproc

;; Writes the mask's address and size to the scan.
.proc SetScanMask
    lda ScanMask
    ldy #SCAN_MASK
    sta [Scan],y
    lda ScanMask + 2
.if ROM_VERSION = 3
    ldy #SCAN_MASK + 2
.else
    iny
    iny
.endif
    sta [Scan],y
    lda MaximumWidth
.if ROM_VERSION = 3
    ldy #SCAN_MASK + 4
.else
    iny
    iny
.endif
    sta [Scan],y
    rts
.endproc

.if ROM_VERSION = 3
;; Starts the scan of a region for a copy from the last line up: clears its mask, and finds its last line.
;; In: ScanRegion = the region's address, Scan = the scan's, ScanMask = the mask's
.proc StartRegionScanUp
    lda [ScanRegion]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
    jmp StartRegionScan

    ;; The region has lines.
    HasLines:
    ldx ScanLeft
    lda ScanRight
    jsr FindSpan
    jsr ClearScanMask
    inc RegionsClip
    lda #0
    sta [Scan]
    lda #$FFFF
    ldy #SCAN_DIRECTION
    sta [Scan],y
    lda ScanRegion
    ldy #SCAN_REGION
    sta [Scan],y
    lda ScanRegion + 2
    ldy #SCAN_REGION + 2
    sta [Scan],y
    lda ScanRegion
    clc
    adc [ScanRegion]
    ldy #SCAN_PLACE
    sta [Scan],y
    lda ScanRegion + 2
    adc #0
    ldy #SCAN_PLACE + 2
    sta [Scan],y
    lda ScanMask
    ldy #SCAN_MASK
    sta [Scan],y
    lda ScanMask + 2
    ldy #SCAN_MASK + 2
    sta [Scan],y
    lda MaximumWidth
    ldy #SCAN_MASK + 4
    sta [Scan],y
    lda #REGION_END
    ldy #SCAN_LINE
    sta [Scan],y

    ; The place of the last end mark.
    ldy #SCAN_UP_PLACE
    lda [ScanRegion]
    dec a
    dec a
    sta [Scan],y
    jsr FindLineAbove
    lda ScanLeft
    ldy #SCAN_LEFT
    sta [Scan],y
    lda ScanRight
    ldy #SCAN_RIGHT
    sta [Scan],y
    lda ScanBoundsLeft
    ldy #SCAN_BOUNDS_LEFT
    sta [Scan],y
    rtl
.endproc
.endif

;; Has the scan start with the region's first line.
.proc SetScanPlace
    lda ScanRegion
    clc
    adc #REGION_LINES
    ldy #SCAN_PLACE
    sta [Scan],y
    lda ScanRegion + 2
    adc #0
.if ROM_VERSION = 3
    ldy #SCAN_PLACE + 2
.else
    iny
    iny
.endif
    sta [Scan],y
    rts
.endproc

;; Clears the mask of the scan, for the words of the part.
.proc ClearScanMask
    ldy ScanFirst
    beq HaveFirst
    dey
    dey

    ;; One word more to the left.
    HaveFirst:
    lda #0

    ;; Clears a word.
    NextWord:
    sta [ScanMask],y
    iny
    iny
    cpy ScanLast
    bcc NextWord
    beq NextWord
    rts
.endproc

;; Finds the words of a span in a mask, and the bits of the first and the last word.
;; In: X = the left edge, A = the column right of it
;; Out: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
.proc FindSpan
    txy
.if ROM_VERSION = 3
    clc
.else
    dec a
    sec
.endif
    sbc ScanBoundsLeft
    tax
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScanLast
    txa
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanLastBits,x
    sta ScanLastBits
    tya
    sec
    sbc ScanBoundsLeft
    tax
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScanFirst
    txa
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanFirstBits,x
    sta ScanFirstBits
    rts
.endproc

;; The bits of a word from a pixel on. The first byte of a word has the pixels to the left.
SpanFirstBits:
    .byte $FF, $FF, $7F, $FF, $3F, $FF, $1F, $FF
    .byte $0F, $FF, $07, $FF, $03, $FF, $01, $FF
    .byte $00, $FF, $00, $7F, $00, $3F, $00, $1F
    .byte $00, $0F, $00, $07, $00, $03, $00, $01

;; The bits of a word up to a pixel.
SpanLastBits:
    .byte $80, $00, $C0, $00, $E0, $00, $F0, $00
    .byte $F8, $00, $FC, $00, $FE, $00, $FF, $00
    .byte $FF, $80, $FF, $C0, $FF, $E0, $FF, $F0
    .byte $FF, $F8, $FF, $FC, $FF, $FE, $FF, $FF

;; Goes to the line in <LineNumber> in a region, through <NextRegionLineVector>, and changes the mask for the lines on
;; the way.
;; In: Scan = the scan's address
;; Out: zero = set when the mask stays as it was
.proc NextRegionLine
    lda [Scan]
    bpl HasLines
    jmp IsRectangle

    ;; The region has lines.
    HasLines:
.if ROM_VERSION = 3
    ldy #SCAN_DIRECTION
    lda [Scan],y
    beq GoesDown
    jmp NextRegionLineUp

    ;; The lines come from the top down.
    GoesDown:
.endif
    lda LineNumber
    ldy #SCAN_LINE
    cmp [Scan],y
    bmi FromStart
    ldy #SCAN_NEXT_LINE
    cmp [Scan],y
    bpl GoOn
    jmp Same

    ;; The line is above the one of the mask: starts with the first line again.
    FromStart:
    ldy #SCAN_REGION
    lda [Scan],y
    clc
    adc #REGION_LINES
    tax
.if ROM_VERSION = 3
    ldy #SCAN_REGION + 2
.else
    iny
    iny
.endif
    lda [Scan],y
    adc #0
    ldy #SCAN_PLACE + 2
    sta [Scan],y
.if ROM_VERSION = 3
    ldy #SCAN_PLACE
.else
    dey
    dey
.endif
    txa
    sta [Scan],y
    jsr ReadScan
    ldx ScanLeft
    lda ScanRight
    jsr FindSpan
    ldy #SCAN_MASK
    lda [Scan],y
    sta ScanMask
.if ROM_VERSION = 3
    ldy #SCAN_MASK + 2
.else
    iny
    iny
.endif
    lda [Scan],y
    sta ScanMask + 2
    jsr ClearScanMask
    bra NextLine

    ;; Goes on from the mask.
    GoOn:
    jsr ReadScan

    ;; Has the next line of the region.
    NextLine:
    lda [ScanPlace]
    ldy #SCAN_LINE
    sta [Scan],y
    lda ScanPlace
    ldx ScanPlace + 2
    inc a
    bne SameBank
    inx

    ;; The columns follow the line's number.
    SameBank:
    inc a
    bne HaveColumns
    inx

    ;; Has their address.
    HaveColumns:
    sta ScanPlace
    stx ScanPlace + 2

    ;; Turns the bits of a span over.
    NextSpan:
    lda [ScanPlace]
    cmp #REGION_END
    beq LineDone
    tax
    inc ScanPlace
    bne FirstSameBank
    inc ScanPlace + 2

    ;; The column after the span.
    FirstSameBank:
    inc ScanPlace
    bne HaveRight
    inc ScanPlace + 2

    ;; Has it.
    HaveRight:
    lda [ScanPlace]
    inc ScanPlace
    bne RightSameBank
    inc ScanPlace + 2

    ;; The next span.
    RightSameBank:
    inc ScanPlace
    bne InPart
    inc ScanPlace + 2

    ;; Is a piece of the span in the part of the line?
    InPart:
    cmp ScanLeft
    bmi NextSpan
    beq NextSpan
    cpx ScanRight
    bpl NextSpan
    cpx ScanLeft
    bpl HaveLeft
    ldx ScanLeft

    ;; Its left edge, or the part's.
    HaveLeft:
    cmp ScanRight
    bmi HaveSpan
    lda ScanRight

    ;; Its right edge, or the part's.
    HaveSpan:
    jsr FindSpan
    jsr InvertSpan
    bra NextSpan

    ;; Has all spans of the line.
    LineDone:
    lda ScanPlace
    ldx ScanPlace + 2
    inc a
    bne EndSameBank
    inx

    ;; The next line follows the end mark.
    EndSameBank:
    inc a
    bne HaveNext
    inx

    ;; Is that line the one that the caller wants?
    HaveNext:
    sta ScanPlace
    stx ScanPlace + 2
    lda [ScanPlace]
    ldy #SCAN_NEXT_LINE
    sta [Scan],y
    cmp LineNumber
    beq GoNext
    bpl KeepPlace

    ;; Not yet, or this one.
    GoNext:
    jmp NextLine

    ;; Keeps the place for the next call.
    KeepPlace:
    ldy #SCAN_PLACE
    lda ScanPlace
    sta [Scan],y
.if ROM_VERSION = 3
    ldy #SCAN_PLACE + 2
.else
    iny
    iny
.endif
    lda ScanPlace + 2
    sta [Scan],y
    bra Changed

    ;; The region is a rectangle.
    IsRectangle:
    lda LineNumber
    ldy #SCAN_LINE
    cmp [Scan],y
    bmi OutsideLines
    ldy #SCAN_NEXT_LINE
    cmp [Scan],y
    bpl OutsideLines
    lda [Scan]
    and #1
    bne Same
    jsr InvertRectangleSpan
    lda [Scan]
    ora #1
    sta [Scan]
    bra Changed

    ;; The line is above or below it.
    OutsideLines:
    lda [Scan]
    and #1
    beq Same
    jsr InvertRectangleSpan
    lda [Scan]
    and #$FFFE
    sta [Scan]

    ;; The mask is another one.
    Changed:
    rep #%00000010
    rtl

    ;; The mask is the same.
    Same:
    sep #%00000010
    rtl
.endproc

.if ROM_VERSION = 3
;; Goes to the line in <LineNumber> in a region with lines, for a copy from the last line up, and changes the mask for
;; the lines on the way. <NextRegionLine> comes here.
;; In: Scan = the scan's address, ScanRegion = the region's
;; Out: zero = set when the mask stays as it was
.proc NextRegionLineUp
    lda LineNumber
    inc a
    ldy #SCAN_LINE
    cmp [Scan],y
    bpl ClearMask
    beq ClearMask
    ldy #SCAN_NEXT_LINE
    cmp [Scan],y
    beq GoOn
    bmi GoOn
    jmp NextRegionLine::Same

    ;; The line is below the one of the mask. The place in the region stays, but a copy never goes back.
    ClearMask:
    ldy #SCAN_LEFT
    lda [Scan],y
    sta ScanLeft
    ldy #SCAN_RIGHT
    lda [Scan],y
    sta ScanRight
    ldy #SCAN_BOUNDS_LEFT
    lda [Scan],y
    sta ScanBoundsLeft
    ldx ScanLeft
    lda ScanRight
    jsr FindSpan
    ldy #SCAN_MASK
    lda [Scan],y
    sta ScanMask
    ldy #SCAN_MASK + 2
    lda [Scan],y
    sta ScanMask + 2
    jsr ClearScanMask
    bra NextLine

    ;; Goes on from the mask.
    GoOn:
    ldy #SCAN_LEFT
    lda [Scan],y
    sta ScanLeft
    ldy #SCAN_RIGHT
    lda [Scan],y
    sta ScanRight
    ldy #SCAN_BOUNDS_LEFT
    lda [Scan],y
    sta ScanBoundsLeft

    ;; Has the next line of the region.
    NextLine:
    ldy #SCAN_UP_PLACE
    lda [Scan],y
    pha
    tay
    lda [ScanRegion],y
    ldy #SCAN_LINE
    sta [Scan],y
    ply
    iny
    iny

    ;; Turns the bits of a span over, when a piece of it is in the part of the line.
    NextSpan:
    lda [ScanRegion],y
    cmp #REGION_END
    beq LineDone
    tax
    iny
    iny
    lda [ScanRegion],y
    iny
    iny
    cmp ScanLeft
    bmi NextSpan
    beq NextSpan
    cpx ScanRight
    bpl NextSpan
    cpx ScanLeft
    bpl HaveLeft
    ldx ScanLeft

    ;; Its left edge, or the part's.
    HaveLeft:
    cmp ScanRight
    bmi HaveSpan
    lda ScanRight

    ;; Its right edge, or the part's.
    HaveSpan:
    phy
    jsr FindSpan
    jsr InvertSpan
    ply
    bra NextSpan

    ;; Has all spans of the line. Is the line above it the one that the caller wants?
    LineDone:
    ldy #SCAN_UP_PLACE
    lda [Scan],y
    tay
    lda [ScanRegion],y
    ldy #SCAN_LINE
    sta [Scan],y
    jsr FindLineAbove
    ldy #SCAN_UP_PLACE
    lda [Scan],y
    tay
    lda [ScanRegion],y
    ldy #SCAN_NEXT_LINE
    sta [Scan],y
    dec a
    cmp LineNumber
    bmi HasLine
    jmp NextLine

    ;; Has it.
    HasLine:
    jmp NextRegionLine::KeepPlace
.endproc
.endif

;; Gets the part of the line and the place in the region from the scan.
.proc ReadScan
    ldy #SCAN_LEFT
    lda [Scan],y
    sta ScanLeft
    ldy #SCAN_RIGHT
    lda [Scan],y
    sta ScanRight
    ldy #SCAN_BOUNDS_LEFT
    lda [Scan],y
    sta ScanBoundsLeft
    ldy #SCAN_PLACE
    lda [Scan],y
    sta ScanPlace
.if ROM_VERSION = 3
    ldy #SCAN_PLACE + 2
.else
    iny
    iny
.endif
    lda [Scan],y
    sta ScanPlace + 2
    rts
.endproc

;; Turns the bits of a rectangle's span over in its mask. Goes on into <InvertSpan>.
.proc InvertRectangleSpan
    ldy #SCAN_REGION
    lda [Scan],y
    sta ScanFirst
.if ROM_VERSION = 3
    ldy #SCAN_FIRST_BITS
.else
    iny
    iny
.endif
    lda [Scan],y
    sta ScanFirstBits
.if ROM_VERSION = 3
    ldy #SCAN_PLACE
.else
    iny
    iny
.endif
    lda [Scan],y
    sta ScanLast
.if ROM_VERSION = 3
    ldy #SCAN_LAST_BITS
.else
    iny
    iny
.endif
    lda [Scan],y
    sta ScanLastBits
.endproc

;; Turns the bits of a span over in the scan's mask.
;; In: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
.proc InvertSpan
    phb
    ldy #SCAN_MASK
    lda [Scan],y
    sta ScanMask

    ; The bank of the mask becomes the data bank.
    phb
    iny
    lda [Scan],y
    sta 0,s
    plb
    jsr InvertWords
    plb
    rts
.endproc

.if ROM_VERSION = 3
;; Finds the region's line above the one that a scan from the last line up has.
;; In: Scan = the scan's address, ScanRegion = the region's
.proc FindLineAbove
    ldy #SCAN_UP_PLACE
    lda [Scan],y
    tay
    dey
    dey

    ;; Goes back to the end mark of the line above it, or to the region's start.
    NextWord:
    cpy #REGION_LINES
    bmi HaveLine
    dey
    dey
    lda [ScanRegion],y
    cmp #REGION_END
    bne NextWord

    ;; The line's number follows.
    HaveLine:
    iny
    iny
    lda [ScanRegion],y
    tyx
    ldy #SCAN_NEXT_LINE
    sta [Scan],y
    txa
    ldy #SCAN_UP_PLACE
    sta [Scan],y
    rts
.endproc
.endif

;; Turns the bits of a span over, with the mask's bank as the data bank.
.proc InvertWords
    lda ScanFirstBits
    ldy ScanFirst
    cpy ScanLast
    bcc HaveBits
    and ScanLastBits

    ;; The first word.
    HaveBits:
    eor (ScanMask),y
    sta (ScanMask),y
    bra WordDone

    ;; A word between the first and the last.
    NextWord:
    lda #$FFFF
    eor (ScanMask),y
    sta (ScanMask),y

    ;; Goes on to the next word.
    WordDone:
    iny
    iny
    cpy ScanLast
    bcc NextWord
    bne Done
    lda ScanLastBits
    eor (ScanMask),y
    sta (ScanMask),y

    ;; Returns.
    Done:
    rts
.endproc

;; Makes the mask of the pixels from the masks of the three regions, through <ExpandThreeMasksVector>: two bits for a
;; pixel of 640 a line, or four for 320.
.proc ExpandThreeMasks
    bit PortScb - 1
    bpl Narrow
    ldy ScanFirst
    beq NextWide
    dey
    dey

    ;; A word for 640 pixels a line.
    NextWide:
    lda [MaskA],y
    and [MaskB],y
    and [MaskC],y
    jsr ExpandWide
    cpy ScanLast
    bcc NextWide
    beq NextWide
    bra Done

    ;; For 320 pixels a line.
    Narrow:
    ldy ScanFirst
    beq HaveNarrow
    dey
    dey

    ;; One word more to the left.
    HaveNarrow:
    lda [MaskA],y
    and [MaskB],y
    and [MaskC],y
    jsr ExpandNarrow
    cpy ScanLast
    bcc HaveNarrow
    beq HaveNarrow

    ;; Returns.
    Done:
    rtl
.endproc

;; Makes the mask of the pixels from the masks of the port's two regions, through <ExpandTwoMasksVector>: two bits for
;; a pixel of 640 a line, or four for 320.
.proc ExpandTwoMasks
    bit PortScb - 1
    bpl Narrow
    ldy ScanFirst
    beq NextWide
    dey
    dey

    ;; A word for 640 pixels a line.
    NextWide:
    lda [MaskA],y
    and [MaskB],y
    jsr ExpandWide
    cpy ScanLast
    bcc NextWide
    beq NextWide
    bra Done

    ;; For 320 pixels a line.
    Narrow:
    ldy ScanFirst
    beq HaveNarrow
    dey
    dey

    ;; One word more to the left.
    HaveNarrow:
    lda [MaskA],y
    and [MaskB],y
    jsr ExpandNarrow
    cpy ScanLast
    bcc HaveNarrow
    beq HaveNarrow

    ;; Returns.
    Done:
    rtl
.endproc

;; Makes the mask of the pixels from the mask of the first region, through <ExpandMaskVector>: two bits for a pixel of
;; 640 a line, or four for 320.
.proc ExpandMask
    bit PortScb - 1
    bpl Narrow
    ldy ScanFirst
    beq NextWide
    dey
    dey

    ;; A word for 640 pixels a line.
    NextWide:
    lda [MaskA],y
    jsr ExpandWide
    cpy ScanLast
    bcc NextWide
    beq NextWide
    bra Done

    ;; For 320 pixels a line.
    Narrow:
    ldy ScanFirst
    beq HaveNarrow
    dey
    dey

    ;; One word more to the left.
    HaveNarrow:
    lda [MaskA],y
    jsr ExpandNarrow
    cpy ScanLast
    bcc HaveNarrow
    beq HaveNarrow

    ;; Returns.
    Done:
    rtl
.endproc

;; Writes the pixels of 16 bits of a mask, for 640 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
.proc ExpandWide
    pha
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    tax
    tya
    asl a
    tay
    txa
    sta [PixelMask],y
    pla
    xba
    and #$FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    iny
    iny
    sta [PixelMask],y
    tya
    lsr a
    tay
    iny
    rts
.endproc

;; The same for 320 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
.proc ExpandNarrow
    pha
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    pha
    lda l:FIRMWARE_BANK + PixelMasks320,x
    tax
    tya
    asl a
    asl a
    tay
    txa
    sta [PixelMask],y
    iny
    iny
    pla
    sta [PixelMask],y
    pla
    xba
    and #$FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    pha
    lda l:FIRMWARE_BANK + PixelMasks320,x
    iny
    iny
    sta [PixelMask],y
    iny
    iny
    pla
    sta [PixelMask],y
    iny
    iny
    tya
    lsr a
    lsr a
    tay
    rts
.endproc

;; The eight pixels of four bits for each byte of a region's mask.
PixelMasks320:
    .repeat 256, Bits
    .byte ((Bits >> 7) & 1) * $F0 | ((Bits >> 6) & 1) * $0F, ((Bits >> 5) & 1) * $F0 | ((Bits >> 4) & 1) * $0F
    .byte ((Bits >> 3) & 1) * $F0 | ((Bits >> 2) & 1) * $0F, ((Bits >> 1) & 1) * $F0 | (Bits & 1) * $0F
    .endrepeat

;; The eight pixels of two bits for each byte of a region's mask.
PixelMasks640:
    .repeat 256, Bits
    .byte ((Bits >> 7) & 1) * $C0 | ((Bits >> 6) & 1) * $30 | ((Bits >> 5) & 1) * $0C | ((Bits >> 4) & 1) * $03
    .byte ((Bits >> 3) & 1) * $C0 | ((Bits >> 2) & 1) * $30 | ((Bits >> 1) & 1) * $0C | (Bits & 1) * $03
    .endrepeat
