; retrocore: style=strict
;; The transfer of pixels: from an image to the port, in the port, and between images ($314D-$3BBC).

;; Copies pixels, through <StdPixelsVector>, and gives the call to the hook when the target is the port's image.
;; Nothing happens while the pen is hidden.
;; Out: A = 0 or the error, carry = set for an error
.proc StdPixels
    ; The hook sees it only when the image is the port's.
    jsr IsPortImage
    bcc Draw
    lda #SHAPE_PIXELS
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    jsr ReturnIfPenHidden
    jml CopyPixelsVector
.endproc

;; Copies pixels from one image to another, through <CopyPixelsVector>. When the source and the image overlap, the
;; lines and words go in the order that does not lose pixels.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyPixels
    phb
    lda SourceScb
    eor PortScb
    and #CONTROL_640
    beq FitTop
    lda #ERROR_PIXELS_DIFFER
    jmp Failed

    ;; Cuts the source's rectangle to its image, and moves the target's.
    FitTop:
    lda SourceBoundsTop
    cmp SourceTop
    bmi FitLeft
    sec
    sbc SourceTop
    clc
    adc PortTop
    sta PortTop
    lda SourceBoundsTop
    sta SourceTop

    ;; The left edge.
    FitLeft:
    lda SourceBoundsLeft
    cmp SourceLeft
    bmi FitBottom
    sec
    sbc SourceLeft
    clc
    adc PortLeft
    sta PortLeft
    lda SourceBoundsLeft
    sta SourceLeft

    ;; The line below.
    FitBottom:
    lda SourceBoundsBottom
    cmp SourceBottom
    bpl FitRight
    sta SourceBottom

    ;; The column right of it.
    FitRight:
    lda SourceBoundsRight
    cmp SourceRight
    bpl CheckHeight
    sta SourceRight

    ;; Is there something left?
    CheckHeight:
    lda SourceTop
    cmp SourceBottom
    bmi CheckWidth
    jmp Done

    ;; The width too.
    CheckWidth:
    lda SourceLeft
    cmp SourceRight
    bmi FindTarget
    jmp Done

    ;; The target has the size of the source.
    FindTarget:
    ldx #2

    ;; Its width, and then its height.
    NextSide:
    lda SourceBottom,x
    sec
    sbc SourceTop,x
    clc
    adc PortTop,x
    sta PortBottom,x
    dex
    dex
    bpl NextSide
    jsl ClipPixelsVector
    bcc Visible
    jmp Unlock

    ;; A part of it shows.
    Visible:
    ldx #6

    ;; Moves an edge of the source like the target's.
    NextEdge:
    lda DrawTop,x
    sec
    sbc PortTop,x
    beq EdgeDone
    clc
    adc SourceTop,x
    sta SourceTop,x

    ;; The next edge.
    EdgeDone:
    dex
    dex
    bpl NextEdge

    ; The cursor's shield has the part that shows.
    lda DrawTop
    sta PortTop
    lda DrawLeft
    sta PortLeft
    lda DrawBottom
    sta PortBottom
    lda DrawRight
    sta PortRight
    jsl JoinRectanglesVector

    ; The rectangle to draw.
    jsl ShieldCursorVector
    lda PortTop
    sta DrawTop
    lda PortLeft
    sta DrawLeft
    lda PortBottom
    sta DrawBottom
    lda PortRight
    sta DrawRight
    ldx #0
    txy
    jsr SameImage
    bcc FindLines

    ; The lines from each image's top.
    lda PortTop
    sec
    sbc BoundsTop
    pha
    lda SourceTop
    sec
    sbc SourceBoundsTop
    cmp 1,s
    bcs NotDown
    dey
    bra HaveOrder

    ;; The pixels stay at their lines or go up. Compares the columns.
    NotDown:
    lda PortLeft
    sec
    sbc BoundsLeft
    sta 1,s
    lda SourceLeft
    sec
    sbc BoundsLeft
    cmp 1,s
    bcs HaveOrder
    dex

    ;; Drops the target's place.
    HaveOrder:
    pla

    ;; Y and X are negative for a copy from the end.
    FindLines:
    sty Upward
    stx Backward
    pea 0
    pea 0
    cpy #0
    bpl FromTop
    lda SourceBottom
    dec a
    bra HaveSourceLine

    ;; Starts with the first line.
    FromTop:
    lda SourceTop

    ;; The address of the source's line.
    HaveSourceLine:
    sec
    sbc SourceBoundsTop
    pha
    pei (SourceRowBytes)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    clc
    adc SourceImage
    sta SourceLine
    txa
    adc SourceImage + 2
    sta SourceLine + 2
    pea 0
    pea 0
    bit Upward
    bpl TargetFromTop
    lda PortBottom
    dec a
    bra HaveTargetLine

    ;; Starts with the first line.
    TargetFromTop:
    lda PortTop

    ;; The address of the image's line.
    HaveTargetLine:
    sec
    sbc BoundsTop
    pha
    pei (PortRowBytes)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    clc
    adc PortImage
    sta TargetLine
    txa
    adc PortImage + 2
    sta TargetLine + 2
.if ROM_VERSION != 3
    jsl FindPixelBytesVector
    jsl PlaceScansVector
    jsl StartThreeScansVector
    jsl ChoosePixelSlabVector
.endif

    ; The bank of the image.
    pei (TargetLine + 1)
    plb
    plb
    clv
    lda TransferMode
    bpl CopyLines
    sep #%01000000

    ;; Keeps V, which turns the source over.
    CopyLines:
    php
    lda PortBottom
    dec a
    sta LineNumber
    bit Upward
.if ROM_VERSION = 3
    bmi LastFirst
.else
    bmi NextLineUp
.endif
    lda PortTop
    sta LineNumber
.if ROM_VERSION = 3
    jsl FindPixelBytesVector
    jsl PlaceScansVector
    jsl StartThreeScansVector
    jsl ChoosePixelSlabVector
.endif

    ;; Copies a line.
    NextLine:
    jsl NextThreeScansVector
    plp
    php
    jsl DrawSlabVector
    lda LineNumber
    inc a
    cmp PortBottom
    bpl Finish
    sta LineNumber
    lda SourceRowBytes
    clc
    adc SourceLine
    sta SourceLine
    bcc NextTargetLine
    inc SourceLine + 2

    ;; The image's next line.
    NextTargetLine:
    lda PortRowBytes
    clc
    adc TargetLine
    sta TargetLine
    bcc LineDone
    inc TargetLine + 2
    phb
    lda TargetLine + 1
    sta 0,s
    plb

    ;; Goes on.
    LineDone:
    bra NextLine

.if ROM_VERSION = 3
    ;; Goes from the last line up.
    LastFirst:
    jsl FindPixelBytesVector
    jsl PlaceScansVector
    jsl FIRMWARE_BANK + StartThreeScansUp
    jsl ChoosePixelSlabVector
.endif

    ;; Copies a line, from the last one up.
    NextLineUp:
    jsl NextThreeScansVector
    plp
    php
    jsl DrawSlabVector
    lda LineNumber
    dec a
    cmp PortTop
    bmi Finish
    sta LineNumber
    lda SourceLine
    sec
    sbc SourceRowBytes
    sta SourceLine
    bcs NextTargetLineUp
    dec SourceLine + 2

    ;; The image's line above.
    NextTargetLineUp:
    lda TargetLine
    sec
    sbc PortRowBytes
    sta TargetLine
    bcs LineUpDone
    dec TargetLine + 2
    phb
    lda TargetLine + 1
    sta 0,s
    plb

    ;; Goes on.
    LineUpDone:
    bra NextLineUp

    ;; Has all lines.
    Finish:
    jsl UnshieldCursorVector
    plp

    ;; Unlocks the regions.
    Unlock:
    jsl UnlockAllRegionsVector

    ;; There is no error.
    Done:
    plb
    lda #0
    clc
    rtl

    ;; Gives the error.
    Failed:
    plb
    sec
    rtl

    ;; Whether the source is the image: sets the carry when it is.
    SameImage:
    lda SourceImage
    cmp PortImage
    bne OtherImage
    lda SourceImage + 1
    cmp PortImage + 1
    bne OtherImage
    sec
    rts

    ;; It is another one.
    OtherImage:
    clc
    rts
.endproc

.if ROM_VERSION != 3
;; Whether the target is the image of the port.
;; Out: carry = set when it is
.proc IsPortImage
    ldy #PORT_RECTANGLE - 2

    ;; Compares a word of the description.
    NextWord:
    tyx
    lda [Port],y
    cmp PortScb,x
    bne Other
    dey
    dey
    bpl NextWord
    sec
    rts

    ;; It is another image.
    Other:
    clc
    rts
.endproc
.endif

;; Finds the part of the target that shows: in the target's rectangle, in the third region, and in the port's
;; rectangle and regions, through <ClipPixelsVector>.
;; Out: carry = clear when a part shows
.proc ClipPixels
    jsr LockRegionA
    jsr LockRegionB
    jsr LockRegionC
    ldy #REGION_TOP
    lda [RegionCData],y
    cmp PortTop
    bpl HaveTop
    lda PortTop

    ;; The top.
    HaveTop:
    sta DrawTop
    iny
    iny
    lda [RegionCData],y
    cmp PortLeft
    bpl HaveLeft
    lda PortLeft

    ;; The left edge.
    HaveLeft:
    sta DrawLeft
    iny
    iny
    lda [RegionCData],y
    cmp PortBottom
    bmi HaveBottom
    lda PortBottom

    ;; The line below.
    HaveBottom:
    sta DrawBottom
    iny
    iny
    lda [RegionCData],y
    cmp PortRight
    bmi HaveRight
    lda PortRight

    ;; The column right of it.
    HaveRight:
    sta DrawRight
    bit ClipToPort
    bpl ClipToRegions
    jsr IsPortImage
    bcc ClipToRegions
    ldy #PORT_RECTANGLE
    lda [Port],y
    cmp DrawTop
    bmi HavePortTop
    sta DrawTop

    ;; The port's top.
    HavePortTop:
    iny
    iny
    lda [Port],y
    cmp DrawLeft
    bmi HavePortLeft
    sta DrawLeft

    ;; The port's left edge.
    HavePortLeft:
    iny
    iny
    lda [Port],y
    cmp DrawBottom
    bpl HavePortBottom
    sta DrawBottom

    ;; The line below the port.
    HavePortBottom:
    iny
    iny
    lda [Port],y
    cmp DrawRight
    bpl ClipToRegions
    sta DrawRight

    ;; The port's regions and the image.
    ClipToRegions:
    jsl ClipDrawBoundsVector
    rtl
.endproc

;; When the image is the source too, makes the part for the cursor's shield the smallest rectangle around the source
;; and the target, through <JoinRectanglesVector>.
.proc JoinRectangles
    jsr CopyPixels::SameImage
    bcc Done
    lda PortTop
    cmp SourceTop
    bmi HaveTop
    lda SourceTop

    ;; The top.
    HaveTop:
    sta DrawTop
    lda PortLeft
    cmp SourceLeft
    bmi HaveLeft
    lda SourceLeft

    ;; The left edge.
    HaveLeft:
    sta DrawLeft
    lda PortBottom
    cmp SourceBottom
    bpl HaveBottom
    lda SourceBottom

    ;; The line below.
    HaveBottom:
    sta DrawBottom
    lda PortRight
    cmp SourceRight
    bpl HaveRight
    lda SourceRight

    ;; The column right of it.
    HaveRight:
    sta DrawRight

    ;; Returns.
    Done:
    rtl
.endproc

;; PPToPort: copies pixels from an image to the current port, clipped by the port and its regions. The coordinates are
;; the port's.
;; Out: A = 0 or the error, carry = set for an error
.proc PPToPort
    ;; The mode.
    GivenMode = $09

    ;; The top in the port.
    NewTop = $0B

    ;; The left edge in the port.
    NewLeft = $0D

    ;; The address of the rectangle in the source.
    Rectangle = $0F

    ;; The address of the source's description.
    Record = $13

    jsr StartCall
    lda Record,s
    sta Work2
    lda Record + 2,s
    sta Work2 + 2
    ldy #PORT_RECTANGLE - 2

    ;; Copies the description of the source.
    NextWord:
    tyx
    lda [Work2],y
    sta SourceScb,x
    dey
    dey
    bpl NextWord
    jsl CopyPortHeadVector
    lda Rectangle,s
    sta Work2
    lda Rectangle + 2,s
    sta Work2 + 2
    ldy #6

    ;; Copies the source's rectangle.
    NextEdge:
    tyx
    lda [Work2],y
    sta SourceTop,x
    dey
    dey
    bpl NextEdge
    lda NewTop,s
    sta PortTop
    lda NewLeft,s
    sta PortLeft
    lda SourceBottom
    sec
    sbc SourceTop
    clc
    adc PortTop
    sta PortBottom
    lda SourceRight
    sec
    sbc SourceLeft
    clc
    adc PortLeft
    sta PortRight
    lda GivenMode,s
    sta TransferMode
    jsl LockPortRegionsVector
    lda #EverywhereRegion
    sta RegionC
    lda #FIRMWARE_BANK >> 16
    sta RegionC + 2
    lda #$8000
    sta ClipToPort
    jsl FIRMWARE_BANK + CallPixels
.if ROM_VERSION = 3
    ; A program's own procedure may have changed all but this.
    pha
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
    pla
.endif
    tax
    ldy #14
    jmp EndBusyCall::WithError
.endproc

.if ROM_VERSION != 3
;; Goes to the standard procedure of pixels: the vector, or the program's own when the image is the port's.
.proc CallPixels
    jsr IsPortImage
    bcc Standard
    ldy #PORT_PROCEDURES
    lda [Port],y
    sta Work
    iny
    iny
    lda [Port],y
    sta Work + 2
    ora Work
    bne OwnProcedure

    ;; The vector.
    Standard:
    jml StdPixelsVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #32
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc
.endif

;; ScrollRect: moves the pixels of a rectangle in the port, erases what they leave, and gives that part as a region.
;; Out: A = 0 or the error, carry = set for an error
.proc ScrollRect
    ;; The distance down.
    Down = $0D

    ;; The distance to the right.
    Across = $0F

    ;; The address of the rectangle.
    GivenRectangle = $11

    ;; The handle of the region that the pixels come from, and then of what they leave.
    LeftRegion = $03

    ;; The handle of the region that the pixels go to.
    MovedRegion = $07

    ;; The address of the port.
    ScrolledPort = $0B

    ;; The caller's region for what the pixels leave, or 0.
    UpdateRegion = $13

    ;; The distance down.
    MoveDown = $1B

    ;; The distance across.
    MoveAcrossBy = $1D

    ;; The address of the rectangle.
    Rectangle = $1F

    jsr StartCall
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    ldy #PORT_CLIP_REGION - 2

    ;; The source and the target are the port's image.
    NextWord:
    tyx
    lda [Port],y
    sta SourceScb,x
    sta PortScb,x
    dey
    dey
    bpl NextWord
    phb
    lda GivenRectangle + 1,s
    tax
    lda GivenRectangle + 1 + 1,s
    phb
    sta 0,s
    plb
    lda a:0,x
    cmp SourceTop
    bmi HaveTop
    sta SourceTop
    sta PortTop

    ;; The rectangle in the port.
    HaveTop:
    lda a:2,x
    cmp SourceLeft
    bmi HaveLeft
    sta SourceLeft
    sta PortLeft

    ;; The left edge.
    HaveLeft:
    lda a:4,x
    cmp SourceBottom
    bpl HaveBottom
    sta SourceBottom
    sta PortBottom

    ;; The line below.
    HaveBottom:
    lda a:6,x
    cmp SourceRight
    bpl HaveRight
    sta SourceRight
    sta PortRight

    ;; Has the rectangle as source and target.
    HaveRight:
    plb
    lda Down,s
    bmi Up
    clc
    adc PortTop
    sta PortTop
    lda SourceBottom
    sec
    sbc Down,s
    sta SourceBottom
    bra MoveAcross

    ;; The pixels go up.
    Up:
    clc
    adc PortBottom
    sta PortBottom
    lda SourceTop
    sec
    sbc Down,s
    sta SourceTop

    ;; The columns.
    MoveAcross:
    lda Across,s
    bmi ToLeft
    clc
    adc PortLeft
    sta PortLeft
    lda SourceRight
    sec
    sbc Across,s
    sta SourceRight
    bra KeepWork

    ;; The pixels go to the left.
    ToLeft:
    clc
    adc PortRight
    sta PortRight
    lda SourceLeft
    sec
    sbc Across,s
    sta SourceLeft

    ;; Keeps the direct page from <ShapeTop> on, which the regions use.
    KeepWork:
    stz TransferMode
    tdc
    tax
    ldy #$42

    ;; Keeps a word.
    NextKept:
    lda l:ShapeTop,x
    sta l:QUICKDRAW_PAGE_2,x
    inx
    inx
    dey
    dey
    bpl NextKept
    lda Port + 2
    pha
    lda Port
    pha
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcc HaveFirst
    plx
    plx
    jmp End

    ;; Has the first region.
    HaveFirst:
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcc HaveSecond
    plx
    plx
    plx
    ply
    pha
    phy
    phx
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    pla
    jmp End

    ;; Has the second one.
    HaveSecond:
    phd
    tsc
    tcd
    pei (LeftRegion + 2)
    pei (LeftRegion)
    pei (Rectangle + 2)
    pei (Rectangle)
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    bcc CutVisible
    jmp Failed

    ;; The part of the rectangle in the visible region.
    CutVisible:
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldy #30
    lda [ScrolledPort],y
    pha
    dey
    dey
    lda [ScrolledPort],y
    pha
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    bcc CutClip
    jmp Failed

    ;; The part of it in the clipping region.
    CutClip:
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldy #26
    lda [ScrolledPort],y
    pha
    dey
    dey
    lda [ScrolledPort],y
    pha
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    bcc CopyRegion
    jmp Failed

    ;; A copy.
    CopyRegion:
    pei (LeftRegion + 2)
    pei (LeftRegion)
    pei (MovedRegion + 2)
    pei (MovedRegion)
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bcc MoveRegion
    jmp Failed

    ;; The copy moves with the pixels.
    MoveRegion:
    pei (MovedRegion + 2)
    pei (MovedRegion)
    pei (MoveAcrossBy)
    pei (MoveDown)
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    bcc GetWork
    jmp Failed

    ;; The two regions are the clip of the transfer.
    GetWork:
    pld
    pla
    sta RegionA
    pla
    sta RegionA + 2
    pla
    sta RegionB
    pla
    sta RegionB + 2
    pla
    pla
    lda #EverywhereRegion
    sta RegionC
    lda #FIRMWARE_BANK >> 16
    sta RegionC + 2
    tdc
    tax
    ldy #$42

    ;; Gets a word back.
    NextGiven:
    lda l:QUICKDRAW_PAGE_2,x
    sta l:ShapeTop,x
    inx
    inx
    dey
    dey
    bpl NextGiven
    stz ClipToPort
    jsl CopyPixelsVector
    bcs End
    pei (RegionB + 2)
    pei (RegionB)
    pei (RegionA + 2)
    pei (RegionA)
    phd
    tsc
    tcd
    pei (LeftRegion + 2)
    pei (LeftRegion)
    pei (MovedRegion + 2)
    pei (MovedRegion)
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    bcs Failed
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldx #TOOL_ERASE_RGN
    jsl ToolDispatcher
    lda UpdateRegion
    ora UpdateRegion + 2
    beq Finish
    pei (LeftRegion + 2)
    pei (LeftRegion)
    pei (UpdateRegion + 2)
    pei (UpdateRegion)
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bcs Failed

    ;; Disposes of the two regions.
    Finish:
    pld
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    ldy #12
    jmp EndBusyCall

    ;; Disposes of the two regions, and gives the error.
    Failed:
    pha
    pei (LeftRegion + 2)
    pei (LeftRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    pei (MovedRegion + 2)
    pei (MovedRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    pla
    pld

    ;; Ends the call.
    End:
    tax
    ldy #12
    jmp EndBusyCall::WithError
.endproc

;; PaintPixels: copies pixels between two images that a record describes, clipped by a region of the caller's or by
;; nothing.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintPixels
    ;; The address of the record.
    Record = $09

    jsr StartCall
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    lda Record,s
    sta Work
    tax
    lda Record + 1,s
    phb
    pha
    plb
    plb
    lda a:0,x
    sta Work2
    lda a:1,x
    sta Work2 + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies the description of the source.
    NextWord:
    tyx
    lda [Work2],y
    sta SourceScb,x
    dey
    dey
    bpl NextWord
    ldx Work
    lda a:4,x
    sta Work2
    lda a:5,x
    sta Work2 + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies the description of the target.
    NextTarget:
    tyx
    lda [Work2],y
    sta PortScb,x
    dey
    dey
    bpl NextTarget
    ldx Work
    lda a:8,x
    sta Work2
    lda a:9,x
    sta Work2 + 1
    ldy #6

    ;; Copies the source's rectangle.
    NextEdge:
    tyx
    lda [Work2],y
    sta SourceTop,x
    dey
    dey
    bpl NextEdge
    ldx Work
    lda a:12,x
    sta Work2
    lda a:13,x
    sta Work2 + 1
    lda [Work2]
    sta PortTop
    ldy #2
    lda [Work2],y
    sta PortLeft
    lda SourceBottom
    sec
    sbc SourceTop
    clc
    adc PortTop
    sta PortBottom
    lda SourceRight
    sec
    sbc SourceLeft
    clc
    adc PortLeft
    sta PortRight
    lda a:16,x
    sta TransferMode

    ; The regions of the port do not count, so all three are the largest rectangle.
    lda #EverywhereRegion
    sta RegionA
    sta RegionB
    sta RegionC
    lda #FIRMWARE_BANK >> 16
    sta RegionA + 2
    sta RegionB + 2
    sta RegionC + 2
    lda a:18,x
    ora a:20,x
    beq Copy
    lda a:18,x
    sta RegionC
    lda a:20,x
    sta RegionC + 2

    ;; Copies the pixels.
    Copy:
    plb
    stz ClipToPort
    jsl FIRMWARE_BANK + CallPixels
    tax
    ldy #4
    jmp EndBusyCall::WithError
.endproc

;; Finds the first and last words of a line in the source and in the image, and the shift between them, through
;; <FindPixelBytesVector>.
;; Out: PixelShift = twice the bits to shift the source to the right
.proc FindPixelBytes
    bit SourceScb - 1
    bmi Wide
    lda SourceLeft
    sec
    sbc SourceBoundsLeft
    sta PixelShift
    lsr a
    and #$FFFE
    sta FirstSource
    lda SourceRight
    dec a
    sec
    sbc SourceBoundsLeft
    lsr a
    and #$FFFE
    sta LastSource
    lda PortLeft
    sec
    sbc BoundsLeft
    tax
    lsr a
    and #$FFFE
    sta FirstTarget
    lda PortRight
    dec a
    sec
    sbc BoundsLeft
    lsr a
    and #$FFFE
    sta LastTarget
    lda PixelShift
    and #3
    sta PixelShift
    txa
    and #3
    cmp PixelShift
    bcs HavePlace

    ; The image's pixel is to the left of the source's: starts a word earlier.
    dec FirstTarget
    dec FirstTarget
    clc
    adc #4

    ;; The pixels to shift, times four.
    HavePlace:
    sec
    sbc PixelShift
    asl a
    asl a
    bra SetShift

    ;; A pixel has two bits.
    Wide:
    lda SourceLeft
    sec
    sbc SourceBoundsLeft
    sta PixelShift
    lsr a
    lsr a
    and #$FFFE
    sta FirstSource
    lda SourceRight
    dec a
    sec
    sbc SourceBoundsLeft
    lsr a
    lsr a
    and #$FFFE
    sta LastSource
    lda PortLeft
    sec
    sbc BoundsLeft
    tax
    lsr a
    lsr a
    and #$FFFE
    sta FirstTarget
    lda PortRight
    dec a
    sec
    sbc BoundsLeft
    lsr a
    lsr a
    and #$FFFE
    sta LastTarget
    lda PixelShift
    and #7
    sta PixelShift
    txa
    and #7
    cmp PixelShift
    bcs HaveWidePlace
    dec FirstTarget
    dec FirstTarget
    clc
    adc #8

    ;; The pixels to shift, times two.
    HaveWidePlace:
    sec
    sbc PixelShift
    asl a

    ;; Twice the bits.
    SetShift:
    asl a
    sta PixelShift
    lda LastTarget
    sec
    sbc FirstTarget
    sta TargetSpan
    lda LastSource
    sec
    sbc FirstSource
    sta SourceSpan
    cmp TargetSpan
    beq Done
    bcc SourceShorter

    ; The source has a word more: the image starts a word earlier.
    lda #0
    sta FirstBits
    dec FirstTarget
    dec FirstTarget
    inc TargetSpan
    inc TargetSpan
    rtl

    ;; The source has a word less: takes one more.
    SourceShorter:
    inc LastSource
    inc LastSource
    inc SourceSpan
    inc SourceSpan

    ;; Returns.
    Done:
    rtl
.endproc

.if ROM_VERSION = 3
;; Goes to the standard procedure of pixels: the vector, or the program's own when the image is the port's.
.proc CallPixels
    jsr IsPortImage
    bcc Standard
    jsr FindProcedures
    bcs OwnProcedure

    ;; The vector.
    Standard:
    jml StdPixelsVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #32
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Whether the target is the image of the port.
;; Out: carry = set when it is
.proc IsPortImage
    ldy #PORT_RECTANGLE - 2

    ;; Compares a word of the description.
    NextWord:
    tyx
    lda [Port],y
    cmp PortScb,x
    bne Other
    dey
    dey
    bpl NextWord
    sec
    rts

    ;; It is another image.
    Other:
    clc
    rts
.endproc
.endif

;; Sets the first of <QuickDrawVectors> for the mode, the direction and the shift of a transfer, through
;; <ChoosePixelSlabVector>.
.proc ChoosePixelSlab
    lda TransferMode
    and #$7F
    asl a
    asl a
    tax
    lda PixelShift
    beq Straight
    bit Backward
    bpl ShiftedForward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 16,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 18,x
    bra SetHigh

    ;; From the first word to the last.
    ShiftedForward:
    lda l:FIRMWARE_BANK + PixelSlabJumps,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 2,x

    ;; Sets the second word of the jump.
    SetHigh:
    sta DrawSlabVector + 2
    rtl

    ;; There is no shift.
    Straight:
    lda TransferMode

    ; The fast ones need the mode copy, a clip that is a rectangle, at least three words, and the screen as source and
    ; image.
    bne NotFast
    lda RegionsClip
    bne NotFast
    lda TargetSpan
    cmp #4
    bcc NotFast
    lda SourceImage + 1
    cmp PortImage + 1
    bne NotFast
.if ROM_VERSION = 3
    and #$FFF
    cmp #(Screen >> 8) & $FFF
.else
    cmp #Screen >> 8
.endif
    bne NotFast
    sec
    bra HaveSpeed

    ;; One of the routines for all cases.
    NotFast:
    clc

    ;; The carry is set for the fast ones.
    HaveSpeed:
    bit Backward
    bpl Forward
    bcc SlowBackward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 64
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 66
    bra SetHigh

    ;; From the last word to the first.
    SlowBackward:
    lda l:FIRMWARE_BANK + PixelSlabJumps + 48,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 50,x
    bra SetHigh

    ;; From the first word to the last.
    Forward:
    bcc SlowForward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 68
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 70
    bra SetHigh

    ;; One of the routines for all cases.
    SlowForward:
    lda l:FIRMWARE_BANK + PixelSlabJumps + 32,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 34,x
    bra SetHigh
.endproc

;; The jumps of <ChoosePixelSlab>: four modes each shifted forward, shifted backward, straight forward and straight
;; backward, and then the two fast ones.
PixelSlabJumps:
    jml FIRMWARE_BANK + CopyShiftedForward
    jml FIRMWARE_BANK + OrShiftedForward
    jml FIRMWARE_BANK + ExclusiveOrShiftedForward
    jml FIRMWARE_BANK + BitClearShiftedForward
    jml FIRMWARE_BANK + CopyShiftedBackward
    jml FIRMWARE_BANK + OrShiftedBackward
    jml FIRMWARE_BANK + ExclusiveOrShiftedBackward
    jml FIRMWARE_BANK + BitClearShiftedBackward
    jml FIRMWARE_BANK + CopyStraightForward
    jml FIRMWARE_BANK + OrStraightForward
    jml FIRMWARE_BANK + ExclusiveOrStraightForward
    jml FIRMWARE_BANK + BitClearStraightForward
    jml FIRMWARE_BANK + CopyStraightBackward
    jml FIRMWARE_BANK + OrStraightBackward
    jml FIRMWARE_BANK + ExclusiveOrStraightBackward
    jml FIRMWARE_BANK + BitClearStraightBackward
    jml FIRMWARE_BANK + CopyFastBackward
    jml FIRMWARE_BANK + CopyFastForward

;; Shifts a word of an image to the right by <PixelShift>, through <ShiftWordVector>: the bits that stay in the word.
;; Goes on into <ShiftWordBy>.
;; In: A = the word
;; Out: A = the bits
.proc ShiftWord
    ldx PixelShift
.endproc

;; The same with a shift of the caller's, through <ShiftWordByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
.proc ShiftWordBy
    jmp (ShiftWordByRoutines,x)
.endproc

;; The routine of <ShiftWordBy> for each count of bits, 0 to 15.
ShiftWordByRoutines:
    .word Right0, Right1, Right2, Right3
    .word Right4, Right5, Right6, Right7
    .word Right8, Right9, Right10, Right11
    .word Right12, Right13, Right14, Right15

;; Shifts for 15 bits.
.proc Right15
    rol a
    and #$0100
    rtl
.endproc

;; Shifts for 14 bits.
.proc Right14
    rol a
    rol a
    and #$0300
    rtl
.endproc

;; Shifts for 13 bits.
.proc Right13
    rol a
    rol a
    rol a
    and #$0700
    rtl
.endproc

;; Shifts for 12 bits.
.proc Right12
    rol a
    rol a
    rol a
    rol a
    and #$0F00
    rtl
.endproc

;; Shifts for 11 bits.
.proc Right11
    xba
    lsr a
    lsr a
    lsr a
    and #$1F00
    rtl
.endproc

;; Shifts for 10 bits.
.proc Right10
    xba
    lsr a
    lsr a
    and #$3F00
    rtl
.endproc

;; Shifts for 9 bits.
.proc Right9
    xba
    lsr a
    and #$7F00
    rtl
.endproc

;; Shifts for 8 bits.
.proc Right8
    xba
    and #$FF00
    rtl
.endproc

;; Shifts for 7 bits.
.proc Right7
    clc
    adc #$8000
    rol a
    and #$01FF
    xba
    rtl
.endproc

;; Shifts for 6 bits.
.proc Right6
    xba
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    xba
    rtl
.endproc

;; Shifts for 5 bits.
.proc Right5
    xba
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    xba
    rtl
.endproc

;; Shifts for 4 bits.
.proc Right4
    xba
    lsr a
    lsr a
    lsr a
    lsr a
    xba
    rtl
.endproc

;; Shifts for 3 bits.
.proc Right3
    xba
    lsr a
    lsr a
    lsr a
    xba
    rtl
.endproc

;; Shifts for 2 bits.
.proc Right2
    xba
    lsr a
    lsr a
    xba
    rtl
.endproc

;; Shifts for 1 bit.
.proc Right1
    xba
    lsr a
    xba
    rtl
.endproc

;; Shifts for 0 bits.
.proc Right0
    rtl
.endproc

;; The bits of a word of an image that go to the next word in a shift to the right by <PixelShift>, through
;; <ShiftCarryVector>. Goes on into <ShiftCarryBy>.
;; In: A = the word
;; Out: A = the bits
.proc ShiftCarry
    ldx PixelShift
.endproc

;; The same with a shift of the caller's, through <ShiftCarryByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
.proc ShiftCarryBy
    jmp (ShiftCarryByRoutines,x)
.endproc

;; The routine of <ShiftCarryBy> for each count of bits, 0 to 15.
ShiftCarryByRoutines:
    .word Carry0, Carry1, Carry2, Carry3
    .word Carry4, Carry5, Carry6, Carry7
    .word Carry8, Carry9, Carry10, Carry11
    .word Carry12, Carry13, Carry14, Carry15

;; Shifts for 0 bits.
.proc Carry0
    lda #0
    rtl
.endproc

;; Shifts for 1 bit.
.proc Carry1
    ror a
    and #$0080
    rtl
.endproc

;; Shifts for 2 bits.
.proc Carry2
    ror a
    ror a
    and #$00C0
    rtl
.endproc

;; Shifts for 3 bits.
.proc Carry3
    ror a
    ror a
    ror a
    and #$00E0
    rtl
.endproc

;; Shifts for 4 bits.
.proc Carry4
    ror a
    ror a
    ror a
    ror a
    and #$00F0
    rtl
.endproc

;; Shifts for 5 bits.
.proc Carry5
    xba
    rol a
    rol a
    rol a
    and #$00F8
    rtl
.endproc

;; Shifts for 6 bits.
.proc Carry6
    xba
    rol a
    rol a
    and #$00FC
    rtl
.endproc

;; Shifts for 7 bits.
.proc Carry7
    xba
    rol a
    and #$00FE
    rtl
.endproc

;; Shifts for 8 bits.
.proc Carry8
    xba
    and #$00FF
    rtl
.endproc

;; Shifts for 9 bits.
.proc Carry9
    xba
    ror a
    php
    asl a
    plp
    ror a
    and #$80FF
    rtl
.endproc

;; Shifts for 10 bits.
.proc Carry10
    xba
    asl a
    asl a
    asl a
    asl a
    asl a
    asl a
    xba
    rtl
.endproc

;; Shifts for 11 bits.
.proc Carry11
    xba
    asl a
    asl a
    asl a
    asl a
    asl a
    xba
    rtl
.endproc

;; Shifts for 12 bits.
.proc Carry12
    xba
    asl a
    asl a
    asl a
    asl a
    xba
    rtl
.endproc

;; Shifts for 13 bits.
.proc Carry13
    xba
    asl a
    asl a
    asl a
    xba
    rtl
.endproc

;; Shifts for 14 bits.
.proc Carry14
    xba
    asl a
    asl a
    xba
    rtl
.endproc

;; Shifts for 15 bits.
.proc Carry15
    xba
    asl a
    xba
    rtl
.endproc

;; Finds the part of a shape that shows, through <ClipShapeVector>. Goes on into <ClipDrawBounds>.
;; Out: carry = clear when a part shows
.proc ClipShape
    jsr CopyShapeToDraw
.endproc

;; Cuts the rectangle at <DrawTop> to the port's rectangle, its image, and the rectangles of its two regions, through
;; <ClipDrawBoundsVector>.
;; Out: carry = clear when a part shows
.proc ClipDrawBounds
    lda DrawTop
    ldy #REGION_TOP
    cmp PortTop
    bpl TopInPort
    lda PortTop

    ;; The top.
    TopInPort:
    cmp BoundsTop
    bpl TopInImage
    lda BoundsTop

    ;; The image's top.
    TopInImage:
    cmp [RegionAData],y
    bpl TopInClip
    lda [RegionAData],y

    ;; The clipping region's.
    TopInClip:
    cmp [RegionBData],y
    bpl HaveTop
    lda [RegionBData],y

    ;; The visible region's.
    HaveTop:
    sta DrawTop
    lda DrawLeft
    iny
    iny
    cmp PortLeft
    bpl LeftInPort
    lda PortLeft

    ;; The left edge.
    LeftInPort:
    cmp BoundsLeft
    bpl LeftInImage
    lda BoundsLeft

    ;; The image's.
    LeftInImage:
    cmp [RegionAData],y
    bpl LeftInClip
    lda [RegionAData],y

    ;; The clipping region's.
    LeftInClip:
    cmp [RegionBData],y
    bpl HaveLeft
    lda [RegionBData],y

    ;; The visible region's.
    HaveLeft:
    sta DrawLeft
    lda DrawBottom
    iny
    iny
    cmp PortBottom
    bmi BottomInPort
    lda PortBottom

    ;; The line below.
    BottomInPort:
    cmp BoundsBottom
    bmi BottomInImage
    lda BoundsBottom

    ;; The image's.
    BottomInImage:
    cmp [RegionAData],y
    bmi BottomInClip
    lda [RegionAData],y

    ;; The clipping region's.
    BottomInClip:
    cmp [RegionBData],y
    bmi HaveBottom
    lda [RegionBData],y

    ;; The visible region's.
    HaveBottom:
    sta DrawBottom
    lda DrawRight
    iny
    iny
    cmp PortRight
    bmi RightInPort
    lda PortRight

    ;; The column right of it.
    RightInPort:
    cmp BoundsRight
    bmi RightInImage
    lda BoundsRight

    ;; The image's.
    RightInImage:
    cmp [RegionAData],y
    bmi RightInClip
    lda [RegionAData],y

    ;; The clipping region's.
    RightInClip:
    cmp [RegionBData],y
    bmi HaveRight
    lda [RegionBData],y

    ;; The visible region's.
    HaveRight:
    sta DrawRight
    lda DrawTop
    cmp DrawBottom
    bpl Nothing
    lda DrawLeft
    cmp DrawRight
    bpl Nothing
    clc
    rtl

    ;; Nothing shows.
    Nothing:
    sec
    rtl
.endproc

;; Makes the part that shows the rectangle at <ShapeTop>.
.proc CopyClippedToShape
    lda DrawTop
    sta ShapeTop
    lda DrawLeft
    sta ShapeLeft
    lda DrawBottom
    sta ShapeBottom
    lda DrawRight
    sta ShapeRight
    rts
.endproc

;; Copies the rectangle at <ShapeTop> to <DrawTop>.
.proc CopyShapeToDraw
    lda ShapeTop
    sta DrawTop
    lda ShapeLeft
    sta DrawLeft
    lda ShapeBottom
    sta DrawBottom
    lda ShapeRight
    sta DrawRight
    rts
.endproc

;; The arrow for 320 pixels a line, 11 lines of four words. The image, the mask and the hot spot.
ArrowCursor320:
    .word 11, 4
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $F0, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $F0, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $FF, $00, $00, $00, $00
    .byte $0F, $F0, $FF, $00, $00, $00, $00, $00
    .byte $00, $00, $0F, $F0, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $FF, $00, $00, $00, $00, $00, $00, $00
    .byte $FF, $F0, $00, $00, $00, $00, $00, $00
    .byte $FF, $FF, $00, $00, $00, $00, $00, $00
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $F0, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $FF, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $FF, $F0, $00, $00, $00
    .byte $FF, $FF, $FF, $FF, $00, $00, $00, $00
    .byte $FF, $F0, $FF, $FF, $00, $00, $00, $00
    .byte $00, $00, $0F, $FF, $00, $00, $00, $00
    .word 1, 1

;; The arrow for 640 pixels a line, 11 lines of two words. The image, the mask and the hot spot.
ArrowCursor640:
    .word 11, 2
    .byte $00, $00, $00, $00
    .byte $30, $00, $00, $00
    .byte $3C, $00, $00, $00
    .byte $3F, $00, $00, $00
    .byte $3F, $C0, $00, $00
    .byte $3F, $F0, $00, $00
    .byte $3F, $FC, $00, $00
    .byte $3F, $FF, $00, $00
    .byte $3C, $F0, $00, $00
    .byte $00, $3C, $00, $00
    .byte $00, $00, $00, $00
    .byte $F0, $00, $00, $00
    .byte $FC, $00, $00, $00
    .byte $FF, $00, $00, $00
    .byte $FF, $C0, $00, $00
    .byte $FF, $F0, $00, $00
    .byte $FF, $FC, $00, $00
    .byte $FF, $FF, $00, $00
    .byte $FF, $FF, $C0, $00
    .byte $FF, $FF, $C0, $00
    .byte $FC, $FF, $00, $00
    .byte $00, $FF, $00, $00
    .word 1, 1
