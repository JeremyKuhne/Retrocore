; retrocore: style=strict
;; <ScrollRect> ($3486-$3681). ROM 00 has it before <ShiftWord>, and the later ROMs before <PaintPixels>.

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

    StartQuickDrawCall 12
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
.if ROM_VERSION = 0

    ; A bug of Apple's: this ROM keeps nothing, so the regions' calls can change the rectangles.
.else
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
.endif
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
.if ROM_VERSION = 0
    jsr LockRegionA
    jsr LockRegionB
.else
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
.endif
.if ROM_VERSION = 0
    jsl StdPixelsVector
.else
    jsl CopyPixelsVector
.endif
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
.if ROM_VERSION = 0
    jmp ReturnBusy12::PullPage
.else
    ldy #12
    jmp EndBusyCall
.endif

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
.if ROM_VERSION = 0
    jmp ReturnBusy12::PullPageWithError
.else
    ldy #12
    jmp EndBusyCall::WithError
.endif
.endproc
