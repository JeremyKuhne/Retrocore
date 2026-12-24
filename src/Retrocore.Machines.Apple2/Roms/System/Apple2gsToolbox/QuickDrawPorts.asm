; retrocore: style=strict
;; Ports: their start and end, their fields, their patterns and the pen ($12E4-$1AD8). A port is the caller's record
;; of $AA bytes.

;; OpenPort: makes the regions of a port and starts it as <InitPort> does. The port becomes the current one.
;; Out: A = 0 or the error, carry = set for an error
.proc OpenPort
    ;; The address of the port.
    NewPort = $09

    StartQuickDrawCall 4
    lda NewPort,s
    sta Port
    lda NewPort + 2,s
    sta Port + 2
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcs Failed
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcs Failed
    ldy #PORT_CLIP_REGION
    pla
    sta [Port],y
    iny
    iny
    pla
    sta [Port],y
    ldy #PORT_VISIBLE_REGION
    pla
    sta [Port],y
    iny
    iny
    pla
    sta [Port],y
    bra InitPort::SetFields

    ;; A bug of Apple's: the space for the region's handle is still on the stack, and so is the first region's handle
    ;; when there is no room for the second. The end takes its bytes for the program's direct page and return
    ;; addresses.
    Failed:
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; InitPort: gives the fields of a port that has its regions the values of <NewPort320> or <NewPort640>, and makes it
;; the current one.
;; Out: A = 0 or the error, carry = set for an error
.proc InitPort
    ;; The address of the port.
    NewPort = $09

    StartQuickDrawCall 4
    lda NewPort,s
    sta Port
    lda NewPort + 2,s
    sta Port + 2

    ;; Copies the fields after the regions.
    SetFields:
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    ldy #PORT_SIZE - 2

    ;; Copies a word.
    NextField:
    tyx
    lda l:FIRMWARE_BANK + NewPort320,x
    sta [Port],y
    dey
    dey
    cpy #PORT_BACK_PATTERN
    bpl NextField
    bit MasterScb - 1
    bpl Narrow
    ldy #PORT_CLIP_REGION - 2

    ;; Copies the image and the rectangle for 640 pixels a line.
    Next640:
    tyx
    lda l:FIRMWARE_BANK + NewPort640,x
    sta [Port],y
    dey
    dey
    bpl Next640
    bra SetRegions

    ;; The screen has 320 pixels a line.
    Narrow:
    ldy #PORT_CLIP_REGION - 2

    ;; Copies them for 320 pixels a line.
    Next320:
    tyx
    lda l:FIRMWARE_BANK + NewPort320,x
    sta [Port],y
    dey
    dey
    bpl Next320

    ;; The clipping region is the largest, and the visible region is the image's rectangle, which is the port's too.
    SetRegions:
.if ROM_VERSION = 3
    ; With the screen's copy in bank $01, the image is there. The word is the upper two bytes of its address.
    ldy #PORT_IMAGE + 1
    lda ShadowRegister
    and #SHADOW_NO_SUPER_HI_RES
    bne NoShadow
    lda #(SHADOWED_BANK << 8) | $20
    sta [Port],y

    ;; The image is where it was.
    NoShadow:
.endif
    pea FIRMWARE_BANK >> 16
    pea EverywhereRegion
    ldy #PORT_CLIP_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bcs Failed
    ldy #PORT_VISIBLE_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    lda Port
    clc
    adc #PORT_BOUNDS
    pei (Port + 2)
    pha
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    bcs Failed

    ; The system's font.
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_FONT
    lda <SystemFont,x
    sta [Port],y
    iny
    iny
    lda <SystemFont + 2,x
    sta [Port],y
    jmp ReturnBusy4::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; ClosePort: disposes of the regions of a port.
;; Out: A = 0 or the error, carry = set for an error
.proc ClosePort
    ;; The address of the port.
    ClosedPort = $09

.if ROM_VERSION = 0
    ldx #4
    jsr StartCall
.endif
    phd
    tsc
    tcd
    ldy #PORT_CLIP_REGION + 2
    jsr DisposeRegion
    bcs Failed
    ldy #PORT_VISIBLE_REGION + 2
    jsr DisposeRegion
    bcs Failed
.if ROM_VERSION = 0
    jmp ReturnBusy4::PullPage
.else
    jmp Return4::PullPage
.endif

    ;; Gives the error.
    Failed:
    tax
.if ROM_VERSION = 0
    jmp ReturnBusy4::PullPageWithError
.else
    jmp Return4::PullPageWithError
.endif

    ;; Disposes of the region whose handle's high word is at Y of the port.
    DisposeRegion:
    lda [ClosedPort],y
    pha
    dey
    dey
    lda [ClosedPort],y
    pha
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    rts
.endproc

;; SetPort: makes a port the current one.
;; Out: A = 0, carry = clear
.proc SetPort
    ;; The address of the port.
    NewPort = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    lda NewPort,s
    sta Port
    lda NewPort + 1,s
    sta Port + 1
    jmp ReturnBusy4::PullPage
.endproc

;; GetPort: gives the address of the current port.
;; Out: A = 0, carry = clear
.proc GetPort
    ;; The address of the port.
    Result = $09

    ; A bug of Apple's in ROM 00, as in <GetSysFont>: this has no parameters, so when QuickDraw II has not started, the
    ; room for the result goes from the stack.
    StartQuickDrawCall 4
    lda Port
    sta Result,s
.if ROM_VERSION = 0
    lda Port + 1
    sta Result + 1,s
.else
    lda Port + 2
    and #$00FF
    sta Result + 2,s
.endif
    jmp ReturnBusy0::PullPage
.endproc

;; SetPortLoc: gives the current port another image: its mode, address, line size and rectangle.
;; Out: A = 0, carry = clear
.proc SetPortLoc
    ;; The address of the caller's description of an image.
    Record = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    lda Record,s
    sta Work
    lda Record + 1,s
    sta Work + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies a word.
    NextWord:
    lda [Work],y
    sta [Port],y
    dey
    dey
    bpl NextWord
    jmp ReturnBusy4::PullPage
.endproc

;; GetPortLoc: writes the description of the current port's image to the caller's record.
;; Out: A = 0, carry = clear
.proc GetPortLoc
    ;; The address for the description of the image.
    Record = $09

    StartQuickDrawCall 4
    lda Record,s
    sta Work
    lda Record + 1,s
    sta Work + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta [Work],y
    dey
    dey
    bpl NextWord
    jmp ReturnBusy4::PullPage
.endproc

;; SetPortRect: sets the rectangle of the current port.
;; Out: A = 0, carry = clear
.proc SetPortRect
    ;; The address of the rectangle.
    Rectangle = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    phb
    lda Rectangle + 1,s
    tax
    lda Rectangle + 1 + 1,s
    pha
    plb
    plb
    ldy #PORT_RECTANGLE

    ;; Copies a word.
    NextWord:
    lda a:0,x
    sta [Port],y
    inx
    inx
    iny
    iny
    cpy #PORT_CLIP_REGION
    bcc NextWord
    plb
    jmp ReturnBusy4::PullPage
.endproc

;; GetPortRect: writes the rectangle of the current port to the caller's.
;; Out: A = 0, carry = clear
.proc GetPortRect
    ;; The address for the rectangle.
    Rectangle = $09

    StartQuickDrawCall 4
    phb
    lda Rectangle + 1,s
    tax
    lda Rectangle + 1 + 1,s
    pha
    plb
    plb
    ldy #PORT_RECTANGLE

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta a:0,x
    inx
    inx
    iny
    iny
    cpy #PORT_CLIP_REGION
    bcc NextWord
    plb
    jmp ReturnBusy4::PullPage
.endproc

;; SetPortSize: gives the port's rectangle another height and width. Its top left corner stays.
;; Out: A = 0, carry = clear
.proc SetPortSize
    ;; The height.
    NewHeight = $09

    ;; The width.
    NewWidth = $0B

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    jsl CopyPortHeadVector
    lda NewHeight,s
    clc
    adc PortTop
    sta PortBottom
    lda NewWidth,s
    clc
    adc PortLeft
    sta PortRight
    jsl FIRMWARE_BANK + StorePortHead
    jmp ReturnBusy4::PullPage
.endproc

;; MovePortTo: moves the port's rectangle to a point. Its size stays.
;; Out: A = 0, carry = clear
.proc MovePortTo
    ;; The top.
    NewTop = $09

    ;; The left edge.
    NewLeft = $0B

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    jsl CopyPortHeadVector
    lda PortBottom
    sec
    sbc PortTop
    clc
    adc NewTop,s
    sta PortBottom
    lda NewTop,s
    sta PortTop
    lda PortRight
    sec
    sbc PortLeft
    clc
    adc NewLeft,s
    sta PortRight
    lda NewLeft,s
    sta PortLeft
    jsl FIRMWARE_BANK + StorePortHead
    jmp ReturnBusy4::PullPage
.endproc

;; SetOrigin: gives the top left corner of the port's rectangle other coordinates. The rectangle of the image and the
;; visible region move with it, and the clipping region does not.
;; Out: A = 0 or the error, carry = set for an error
.proc SetOrigin
    ;; The top.
    NewTop = $09

    ;; The left edge.
    NewLeft = $0B

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    jsl CopyPortHeadVector
    lda NewTop,s
    sec
    sbc PortTop
    tay
    clc
    adc BoundsTop
    sta BoundsTop
    tya
    clc
    adc BoundsBottom
    sta BoundsBottom

    ; X is the change down, and in the next part Y is the change across.
    tya
    clc
    adc PortTop
    sta PortTop
    tya
    clc
    adc PortBottom
    sta PortBottom
    tyx
    lda NewLeft,s
    sec
    sbc PortLeft
    tay
    clc
    adc BoundsLeft
    sta BoundsLeft
    tya
    clc
    adc BoundsRight
    sta BoundsRight
    tya
    clc
    adc PortLeft
    sta PortLeft
    tya
    clc
    adc PortRight
    sta PortRight
    pea 0
    pea 0
    phy
    phx
    ldy #PORT_VISIBLE_REGION
    lda [Port],y
    sta 5,s
    iny
    iny
    lda [Port],y
    sta 7,s
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    bcs Failed
    jsl FIRMWARE_BANK + StorePortHead
    jmp ReturnBusy4::PullPage

    ;; Gives the error. The port has its old rectangles still.
    Failed:
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; SetClip: copies a region to the clipping region.
;; Out: A = 0 or the error, carry = set for an error
.proc SetClip
    ;; The handle of the region.
    Region = $09

    StartQuickDrawCall 4
    lda Region,s
    tax
    lda Region + 2,s
    pha
    phx
    ldy #PORT_CLIP_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; GetClip: copies the clipping region to a region.
;; Out: A = 0 or the error, carry = set for an error
.proc GetClip
    ;; The handle of the caller's region.
    Region = $09

    StartQuickDrawCall 4
    ldy #PORT_CLIP_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    lda Region + 4,s
    tax
    lda Region + 2 + 4,s
    pha
    phx
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; ClipRect: makes the clipping region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc ClipRect
    ;; The address of the rectangle.
    Rectangle = $09

    StartQuickDrawCall 4
    ldy #PORT_CLIP_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    lda Rectangle + 4,s
    tax
    lda Rectangle + 2 + 4,s
    pha
    phx
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; SetVisRgn: copies a region to the visible region.
;; Out: A = 0 or the error, carry = set for an error
.proc SetVisRgn
    ;; The handle of the region.
    Region = $09

    StartQuickDrawCall 4
    lda Region,s
    tax
    lda Region + 2,s
    pha
    phx
    ldy #PORT_VISIBLE_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; GetVisRgn: copies the visible region to a region.
;; Out: A = 0 or the error, carry = set for an error
.proc GetVisRgn
    ;; The handle of the caller's region.
    Region = $09

    StartQuickDrawCall 4
    ldy #PORT_VISIBLE_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    lda Region + 4,s
    tax
    lda Region + 2 + 4,s
    pha
    phx
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; HidePen: lowers the pen's level by one, so that nothing is drawn while it is negative.
;; Out: A = 0, carry = clear
.proc HidePen
    StartQuickDrawCall 0
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    dec a
    sta [Port],y
.if ROM_VERSION = 3
    bpl StillShown
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_STATE_BITS
    sta <PortKnown,x

    ;; The pen draws still.
    StillShown:
.endif
    jmp ReturnBusy0::PullPage
.endproc

;; ShowPen: raises the pen's level by one.
;; Out: A = 0, carry = clear
.proc ShowPen
    StartQuickDrawCall 0
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    inc a
    sta [Port],y
    jmp ReturnBusy0::PullPage
.endproc

;; GetPen: writes the pen's place to the caller's point.
;; Out: A = 0, carry = clear
.proc GetPen
    ;; The address for the point.
    Point = $09

    StartQuickDrawCall 4
    lda Point,s
    sta Work
    lda Point + 1,s
    sta Work + 1
    ldy #PORT_PEN_PLACE
    lda [Port],y
    sta [Work]
    iny
    iny
    lda [Port],y
    ldy #2
    sta [Work],y
    jmp ReturnBusy4::PullPage
.endproc

;; GetPenState: writes the pen's place, size, mode, pattern and mask to the caller's record.
;; Out: A = 0, carry = clear
.proc GetPenState
    ;; The address for the pen's state.
    Record = $09

    StartQuickDrawCall 4
    lda Record,s
    tax
    lda Record + 1,s
    phb
    pha
    plb
    plb
    ldy #PORT_PEN_PLACE

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta a:0,x
    inx
    inx
    iny
    iny
    cpy #PORT_PEN_HIDDEN
    bcc NextWord
    plb
    jmp ReturnBusy4::PullPage
.endproc

;; SetPenState: sets the pen's place, size, mode, pattern and mask from a record.
;; Out: A = 0, carry = clear
.proc SetPenState
    ;; The address of the pen's state.
    Record = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    lda Record,s
    tax
    lda Record + 1,s
    phb
    pha
    plb
    plb
    ldy #PORT_PEN_PLACE

    ;; Copies a word.
    NextWord:
    lda a:0,x
    sta [Port],y
    inx
    inx
    iny
    iny
    cpy #PORT_PEN_HIDDEN
    bcc NextWord
    plb
    jmp ReturnBusy4::PullPage
.endproc

.if ROM_VERSION = 0
;; SetPenMode: sets the mode of the pen of the current port.
;; Out: A = 0, carry = clear
.proc SetPenMode
    ldy #PORT_PEN_MODE
    jmp SetPortWord
.endproc

;; GetPenMode: gives the mode of the pen of the current port.
;; Out: A = 0, carry = clear
.proc GetPenMode
    ldy #PORT_PEN_MODE
    jmp GetPortWord
.endproc
.endif

;; SetPenPat: sets the pen's pattern.
;; Out: A = 0, carry = clear
.proc SetPenPat
    StartQuickDrawCall 4
    jsl ReadPatternVector
    jsl FIRMWARE_BANK + StorePenPattern
    jmp ReturnBusy4::PullPage
.endproc

;; GetPenPat: writes the pen's pattern to the caller's.
;; Out: A = 0, carry = clear
.proc GetPenPat
    StartQuickDrawCall 4
    jsl CopyPenPatternVector
    jsl FIRMWARE_BANK + WritePattern
    jmp ReturnBusy4::PullPage
.endproc

;; SetSolidPenPat: gives the pen a pattern of one color.
;; Out: A = 0, carry = clear
.proc SetSolidPenPat
    ;; The number of the color.
    Color = $09

    StartQuickDrawCall 2
    lda Color,s
    tax
    lda [Port]
    jsr FillPatternWork
    jsl FIRMWARE_BANK + StorePenPattern
    jmp ReturnBusy2::PullPage
.endproc

;; SetPenMask: sets the pen's mask, eight bytes with a bit for each pixel.
;; Out: A = 0, carry = clear
.proc SetPenMask
    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_MASK_READY
    sta <PortKnown,x
.endif
    jsl FIRMWARE_BANK + ReadPenMask
    jsl FIRMWARE_BANK + StorePenMask
    jmp ReturnBusy4::PullPage
.endproc

;; GetPenMask: writes the pen's mask to the caller's.
;; Out: A = 0, carry = clear
.proc GetPenMask
    StartQuickDrawCall 4
    jsl CopyPenMaskVector
    jsl FIRMWARE_BANK + WritePenMask
    jmp ReturnBusy4::PullPage
.endproc

;; SetBackPat: sets the background's pattern.
;; Out: A = 0, carry = clear
.proc SetBackPat
    StartQuickDrawCall 4
    jsl ReadPatternVector
    jsl FIRMWARE_BANK + StoreBackPattern
    jmp ReturnBusy4::PullPage
.endproc

;; GetBackPat: writes the background's pattern to the caller's.
;; Out: A = 0, carry = clear
.proc GetBackPat
    StartQuickDrawCall 4
    jsl CopyBackPatternVector
    jsl FIRMWARE_BANK + WritePattern
    jmp ReturnBusy4::PullPage
.endproc

;; SetSolidBackPat: gives the background a pattern of one color.
;; Out: A = 0, carry = clear
.proc SetSolidBackPat
    ;; The number of the color.
    Color = $09

    StartQuickDrawCall 2
    lda Color,s
    tax
    lda [Port]
    jsr FillPatternWork
    jsl FIRMWARE_BANK + StoreBackPattern
    jmp ReturnBusy2::PullPage
.endproc

;; SolidPattern: fills the caller's pattern with a color, for the machine's screen mode.
;; Out: A = 0, carry = clear
.proc SolidPattern
    ;; The number of the color.
    Color = $0D

    StartQuickDrawCall 6
    lda Color,s
    tax
    lda MasterScb
    jsr FillPatternWork
    jsl FIRMWARE_BANK + WritePattern
    jmp ReturnBusy6::PullPage
.endproc

;; Fills <PatternWork> with a color.
;; In: X = the color, A = the mode of the image
.proc FillPatternWork
.if ROM_VERSION = 3
    pha
    phx
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_PATTERN_BITS
    sta <PortKnown,x
    plx
    pla
.endif
    jsr ColorToWord
    ldx #QUICKDRAW_PAGE_1

    ;; Sets a word.
    NextWord:
    sta <PatternWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    rts
.endproc

;; Repeats a color for the pixels of a word.
;; In: X = the color, A = the mode of the image
;; Out: A = the word
.proc ColorToWord
    and #CONTROL_640
    beq Narrow
    txa
    and #3
    asl a
    tax
    lda l:FIRMWARE_BANK + ColorWords640,x
    rts

    ;; A pixel has four bits.
    Narrow:
    txa
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + ColorWords320,x
    rts
.endproc

;; A word of pixels for each color at 640 pixels a line.
ColorWords640:
    .word $0000, $5555, $AAAA, $FFFF

;; A word of pixels for each color at 320 pixels a line.
ColorWords320:
    .word $0000, $1111, $2222, $3333, $4444, $5555, $6666, $7777
    .word $8888, $9999, $AAAA, $BBBB, $CCCC, $DDDD, $EEEE, $FFFF

;; SetPenSize: sets the height and the width of the pen.
;; Out: A = 0, carry = clear
.proc SetPenSize
    ;; The height.
    NewHeight = $09

    ;; The width.
    NewWidth = $0B

    StartQuickDrawCall 4
    lda NewHeight,s
    ldy #PORT_PEN_SIZE
    sta [Port],y
    lda NewWidth,s
    iny
    iny
    sta [Port],y
    jmp ReturnBusy4::PullPage
.endproc

;; GetPenSize: writes the pen's height and width to the caller's point.
;; Out: A = 0, carry = clear
.proc GetPenSize
    ;; The address for the size.
    Point = $09

    StartQuickDrawCall 4
    lda Point,s
    sta Work
    lda Point + 1,s
    sta Work + 1
    ldy #PORT_PEN_SIZE
    lda [Port],y
    sta [Work]
    iny
    iny
    lda [Port],y
    ldy #2
    sta [Work],y
    jmp ReturnBusy4::PullPage
.endproc

;; PenNormal: gives the pen its first size, mode, pattern and mask. Its place stays.
;; Out: A = 0, carry = clear
.proc PenNormal
    StartQuickDrawCall 0
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    ldx #0
    ldy #PORT_PEN_SIZE

    ;; Copies a word.
    NextWord:
    lda l:FIRMWARE_BANK + NewPort320 + PORT_PEN_SIZE,x
    sta [Port],y
    inx
    inx
    iny
    iny
    cpy #PORT_PEN_HIDDEN
    bcc NextWord
    jmp ReturnBusy0::PullPage
.endproc

;; MoveTo: moves the pen to a point.
;; Out: A = 0, carry = clear
.proc MoveTo
    ;; The line.
    NewLine = $09

    ;; The column.
    NewColumn = $0B

    StartQuickDrawCall 4
    lda NewLine,s
    ldy #PORT_PEN_PLACE
    sta [Port],y
    lda NewColumn,s
    iny
    iny
    sta [Port],y
    jmp ReturnBusy4::PullPage
.endproc

;; Move: moves the pen by a distance.
;; Out: A = 0, carry = clear
.proc Move
    ;; The distance down.
    Down = $09

    ;; The distance to the right.
    Across = $0B

    StartQuickDrawCall 4
    lda Down,s
    ldy #PORT_PEN_PLACE
    clc
    adc [Port],y
    sta [Port],y
    lda Across,s
    iny
    iny
    clc
    adc [Port],y
    sta [Port],y
    jmp ReturnBusy4::PullPage
.endproc

;; SetFont: sets the port's font, and gives it the ID 0.
;; Out: A = 0, carry = clear
.proc SetFont
    ;; The handle of the font.
    NewFont = $09

    StartQuickDrawCall 4
    lda NewFont,s
.if ROM_VERSION = 3
    cmp #SystemFontPointer & $FFFF
    bne SetHandle
    lda NewFont + 2,s
    cmp #SystemFontPointer >> 16

    ;; Sets the caller's font. A branch to <RomFont> is missing before this.
    SetHandle:
    lda NewFont,s
.endif
    ldy #PORT_FONT
    sta [Port],y
    lda NewFont + 2,s
    iny
    iny
    sta [Port],y
.if ROM_VERSION = 3

    ;; Takes the font's ID away.
    ClearId:
.endif
    ldy #PORT_FONT_ID
    lda #0
    sta [Port],y
    iny
    iny
    sta [Port],y
    jmp ReturnBusy4::PullPage
.if ROM_VERSION = 3

    ;; Takes the fast font for the ROM's, if there is one. Nothing comes here: it is a bug of Apple's.
    RomFont:
    ldx #QUICKDRAW_PAGE_2
    lda <FastFontHandle,x
    ora <FastFontHandle + 2,x
    beq SetHandle
    ldy #PORT_FONT
    lda <FastFontHandle,x
    sta [Port],y
    ldy #PORT_FONT + 2
    lda <FastFontHandle + 2,x
    sta [Port],y
    bra ClearId
.endif
.endproc

.if ROM_VERSION = 0
.include "QuickDrawPortFieldsRom00.asm"
.else
;; SetPenMode: sets the mode of the pen of the current port.
;; Out: A = 0, carry = clear
.proc SetPenMode
    ldy #PORT_PEN_MODE
    bra SetArcRot::SetWord
.endproc

;; SetTextSize: sets the size of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextSize
    ldy #PORT_TEXT_SIZE
    bra SetArcRot::SetWord
.endproc

;; SetFontFlags: sets the font flags of the current port.
;; Out: A = 0, carry = clear
.proc SetFontFlags
    ldy #PORT_FONT_FLAGS
    bra SetArcRot::SetWord
.endproc

;; SetTextFace: sets the style of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextFace
    ldy #PORT_TEXT_FACE
    bra SetArcRot::SetWord
.endproc

;; SetTextMode: sets the mode of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextMode
    ldy #PORT_TEXT_MODE
    bra SetArcRot::SetWord
.endproc

;; SetForeColor: sets the color of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetForeColor
    ldy #PORT_TEXT_COLOR
    bra SetArcRot::SetWord
.endproc

;; SetBackColor: sets the background color of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetBackColor
    ldy #PORT_TEXT_BACK
    bra SetArcRot::SetWord
.endproc

;; SetArcRot: sets the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
.proc SetArcRot
    ;; The value.
    NewValue = $09

    ldy #PORT_ARC_ROTATION

    ;; Sets the word at Y of the port, and ends the call.
    SetWord:
    jsr StartCall
    lda NewValue,s
    sta [Port],y
    jmp ReturnBusy2::PullPage
.endproc

;; SetSpaceExtra: sets the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
.proc SetSpaceExtra
    ldy #PORT_SPACE_EXTRA
    bra SetFontID::SetLong
.endproc

;; SetCharExtra: sets the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
.proc SetCharExtra
    ldy #PORT_CHARACTER_EXTRA
    bra SetFontID::SetLong
.endproc

;; SetPicSave: sets the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
.proc SetPicSave
    ldy #PORT_PICTURE
    bra SetFontID::SetLong
.endproc

;; SetRgnSave: sets the handle of the open region of the current port.
;; Out: A = 0, carry = clear
.proc SetRgnSave
    ldy #PORT_REGION
    bra SetFontID::SetLong
.endproc

;; SetPolySave: sets the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
.proc SetPolySave
    ldy #PORT_POLYGON
    bra SetFontID::SetLong
.endproc

;; SetGrafProcs: sets the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
.proc SetGrafProcs
.if ROM_VERSION = 3
    jsr StartCall
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_STATE_BITS
    sta <PortKnown,x
    ldy #PORT_PROCEDURES
    bra SetFontID::SetWithPort
.else
    ldy #PORT_PROCEDURES
    bra SetFontID::SetLong
.endif
.endproc

;; SetUserField: sets the program's long.
;; Out: A = 0, carry = clear
.proc SetUserField
    ldy #PORT_USER
    bra SetFontID::SetLong
.endproc

;; SetSysField: sets the system's long.
;; Out: A = 0, carry = clear
.proc SetSysField
    ldy #PORT_SYSTEM
    bra SetFontID::SetLong
.endproc

;; SetClipHandle: sets the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
.proc SetClipHandle
    ldy #PORT_CLIP_REGION
    bra SetFontID::SetLong
.endproc

;; SetVisHandle: sets the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
.proc SetVisHandle
    ldy #PORT_VISIBLE_REGION
    bra SetFontID::SetLong
.endproc

;; SetFontID: sets the ID of the font of the current port.
;; Out: A = 0, carry = clear
.proc SetFontID
    ;; The long.
    NewLong = $09

    ldy #PORT_FONT_ID

    ;; Sets the long at Y of the port, and ends the call.
    SetLong:
    jsr StartCall

    ;; Sets it when <StartCall> has been done.
    SetWithPort:
    lda NewLong,s
    sta [Port],y
    lda NewLong + 2,s
    iny
    iny
    sta [Port],y
    jmp ReturnBusy4::PullPage
.endproc

;; GetPenMode: gives the mode of the pen of the current port.
;; Out: A = 0, carry = clear
.proc GetPenMode
    ldy #PORT_PEN_MODE
    bra GetArcRot::GetWord
.endproc

;; GetTextSize: gives the size of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextSize
    ldy #PORT_TEXT_SIZE
    bra GetArcRot::GetWord
.endproc

;; GetFontFlags: gives the font flags of the current port.
;; Out: A = 0, carry = clear
.proc GetFontFlags
    ldy #PORT_FONT_FLAGS
    bra GetArcRot::GetWord
.endproc

;; GetTextFace: gives the style of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextFace
    ldy #PORT_TEXT_FACE
    bra GetArcRot::GetWord
.endproc

;; GetTextMode: gives the mode of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextMode
    ldy #PORT_TEXT_MODE
    bra GetArcRot::GetWord
.endproc

;; GetForeColor: gives the color of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetForeColor
    ldy #PORT_TEXT_COLOR
    bra GetArcRot::GetWord
.endproc

;; GetBackColor: gives the background color of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetBackColor
    ldy #PORT_TEXT_BACK
    bra GetArcRot::GetWord
.endproc

;; GetArcRot: gives the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
.proc GetArcRot
    ;; The value.
    Result = $09

    ldy #PORT_ARC_ROTATION

    ;; Gives the word at Y of the port, and ends the call.
    GetWord:
    jsr StartCall
    lda [Port],y
    sta Result,s
    jmp ReturnBusy0::PullPage
.endproc

;; GetFont: gives the handle of the font of the current port.
;; Out: A = 0, carry = clear
.proc GetFont
    ldy #PORT_FONT
    bra GetVisHandle::GetLong
.endproc

;; GetFontID: gives the ID of the font of the current port.
;; Out: A = 0, carry = clear
.proc GetFontID
    ldy #PORT_FONT_ID
    bra GetVisHandle::GetLong
.endproc

;; GetSpaceExtra: gives the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
.proc GetSpaceExtra
    ldy #PORT_SPACE_EXTRA
    bra GetVisHandle::GetLong
.endproc

;; GetCharExtra: gives the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
.proc GetCharExtra
    ldy #PORT_CHARACTER_EXTRA
    bra GetVisHandle::GetLong
.endproc

;; GetPicSave: gives the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
.proc GetPicSave
    ldy #PORT_PICTURE
    bra GetVisHandle::GetLong
.endproc

;; GetRgnSave: gives the handle of the open region of the current port.
;; Out: A = 0, carry = clear
.proc GetRgnSave
    ldy #PORT_REGION
    bra GetVisHandle::GetLong
.endproc

;; GetPolySave: gives the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
.proc GetPolySave
    ldy #PORT_POLYGON
    bra GetVisHandle::GetLong
.endproc

;; GetGrafProcs: gives the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
.proc GetGrafProcs
    ldy #PORT_PROCEDURES
    bra GetVisHandle::GetLong
.endproc

;; GetUserField: gives the program's long.
;; Out: A = 0, carry = clear
.proc GetUserField
    ldy #PORT_USER
    bra GetVisHandle::GetLong
.endproc

;; GetSysField: gives the system's long.
;; Out: A = 0, carry = clear
.proc GetSysField
    ldy #PORT_SYSTEM
    bra GetVisHandle::GetLong
.endproc

;; GetClipHandle: gives the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
.proc GetClipHandle
    ldy #PORT_CLIP_REGION
    bra GetVisHandle::GetLong
.endproc

;; GetVisHandle: gives the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
.proc GetVisHandle
    ;; The handle of the region.
    Result = $09

    ldy #PORT_VISIBLE_REGION

    ;; Gives the long at Y of the port, and ends the call.
    GetLong:
    jsr StartCall
    lda [Port],y
    sta Result,s
    iny
    iny
    lda [Port],y
    sta Result + 2,s
    jmp ReturnBusy0::PullPage
.endproc
.endif

;; Copies the port's image description and rectangle to the direct page, from <PortScb> to <PortRight>, through
;; <CopyPortHeadVector>.
.proc CopyPortHead
.if ROM_VERSION = 3
    ; The port's bank is the data bank for it.
    phb
    pei (Port + 1)
    plb
    plb
    ldy Port
    .repeat PORT_HEAD_SIZE / 2, i
    lda a:i * 2,y
    sta PortScb + i * 2
    .endrepeat
    plb
    phx
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_HEAD_READY
    sta <PortKnown,x
    plx
.else
    ldy #PORT_CLIP_REGION - 2

    ;; Copies a word.
    NextWord:
    tyx
    lda [Port],y
    sta PortScb,x
    dey
    dey
    bpl NextWord
.endif
    rtl
.endproc

;; Copies the direct page's image description and rectangle back to the port.
.proc StorePortHead
    ldy #PORT_CLIP_REGION - 2

    ;; Copies a word.
    NextWord:
    tyx
    lda PortScb,x
    sta [Port],y
    dey
    dey
    bpl NextWord
    rtl
.endproc

;; Copies the caller's pattern to <PatternWork>, through <ReadPatternVector>.
;; In: 12,s = the address of the pattern, a long
.proc ReadPattern
    ;; The address of the caller's pattern.
    Pattern = $0C

.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_PATTERN_BITS
    sta <PortKnown,x
.endif
    lda Pattern,s
    sta Work
    lda Pattern + 1,s
    sta Work + 1
    ldy #0
    ldx #QUICKDRAW_PAGE_1

    ;; Copies a word.
    NextWord:
    lda [Work],y
    sta <PatternWork,x
    inx
    inx
    iny
    iny
    cpy #32
    bcc NextWord
    rtl
.endproc

;; Copies <PatternWork> to the caller's pattern.
;; In: 12,s = the address of the pattern, a long
.proc WritePattern
    ;; The address for the pattern.
    Pattern = $0C

    lda Pattern,s
    sta Work
    lda Pattern + 1,s
    sta Work + 1
    ldy #0
    ldx #QUICKDRAW_PAGE_1

    ;; Copies a word.
    NextWord:
    lda <PatternWork,x
    sta [Work],y
    inx
    inx
    iny
    iny
    cpy #32
    bcc NextWord
    rtl
.endproc

;; Makes <PatternWork> the pen's pattern, shifted for the image's left edge, through <PreparePenPatternVector>.
.proc PreparePenPattern
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    bpl Prepare
    tay
    and #PORT_PEN_READY
    bne Ready
    tya
    ora #PORT_PEN_READY
    and #$FFFF - PORT_BACK_READY - PORT_PATTERN_PLAIN - PORT_INVERSION_READY
    sta <PortKnown,x

    ;; Copies the pattern, and shifts it for the image's edge.
    Prepare:
    jsl CopyPenPatternVector

    ; A line has 8 pixels, or 16.
    ldy #PORT_ARC_ROTATION
    lda [Port],y
    and PortScb - 1
    bpl Narrow
    lda #15
    bra Shift

    ;; It has 8.
    Narrow:
    lda #7

    ;; Shifts it.
    Shift:
    and BoundsLeft
.else
    jsl CopyPenPatternVector
    lda BoundsLeft
    and #7
.endif
    tay
    jsl ShiftPatternVector
.if ROM_VERSION = 3

    ;; It is ready.
    Ready:
.endif
    rtl
.endproc

;; The same with the background's pattern, through <PrepareBackPatternVector>.
.proc PrepareBackPattern
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    bpl Prepare
    tay
    and #PORT_BACK_READY
    bne Ready
    tya
    ora #PORT_BACK_READY
    and #$FFFF - PORT_PEN_READY - PORT_PATTERN_PLAIN - PORT_INVERSION_READY
    sta <PortKnown,x

    ;; Copies the pattern, and shifts it for the image's edge.
    Prepare:
    jsl CopyBackPatternVector

    ; A line has 8 pixels, or 16.
    ldy #PORT_ARC_ROTATION
    lda [Port],y
    and PortScb - 1
    bpl Narrow
    lda #15
    bra Shift

    ;; It has 8.
    Narrow:
    lda #7

    ;; Shifts it.
    Shift:
    and BoundsLeft
.else
    jsl CopyBackPatternVector
    lda BoundsLeft
    and #7
.endif
    tay
    jsl ShiftPatternVector
.if ROM_VERSION = 3

    ;; It is ready.
    Ready:
.endif
    rtl
.endproc

.if ROM_VERSION = 3
;; Copies the pen's pattern to <PatternWork>, through <CopyPenPatternVector>.
;; <PORT_PATTERN_PLAIN> gets whether all its words are the same.
.proc CopyPenPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_PEN_PATTERN

    ; The first word, to compare the others with.
    lda [Port],y
    pha
    sta <PatternWork,x
    bra GoOn

    ;; Copies a word that should be the same.
    NextSame:
    lda [Port],y
    cmp 1,s
    bne Different
    sta <PatternWork,x

    ;; Goes on.
    GoOn:
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextSame
    pla
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_PATTERN_PLAIN
    sta <PortKnown,x
    rtl

    ;; Copies a word.
    NextWord:
    lda [Port],y

    ;; It is another word: the pattern isn't plain.
    Different:
    sta <PatternWork,x
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    pla
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_PATTERN_PLAIN
    sta <PortKnown,x
    rtl
.endproc
.else
;; Copies the pen's pattern to <PatternWork>, through <CopyPenPatternVector>.
.proc CopyPenPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_PEN_PATTERN

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta <PatternWork,x
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    rtl
.endproc
.endif

.if ROM_VERSION = 3
;; Copies the background's pattern to <PatternWork>, through <CopyBackPatternVector>.
;; <PORT_PATTERN_PLAIN> gets whether all its words are the same.
.proc CopyBackPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_BACK_PATTERN

    ; The first word, to compare the others with.
    lda [Port],y
    pha
    sta <PatternWork,x
    bra GoOn

    ;; Copies a word that should be the same.
    NextSame:
    lda [Port],y
    cmp 1,s
    bne Different
    sta <PatternWork,x

    ;; Goes on.
    GoOn:
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextSame
    pla
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_PATTERN_PLAIN
    sta <PortKnown,x
    rtl

    ;; Copies a word.
    NextWord:
    lda [Port],y

    ;; It is another word: the pattern isn't plain.
    Different:
    sta <PatternWork,x
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    pla
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #$FFFF - PORT_PATTERN_PLAIN
    sta <PortKnown,x
    rtl
.endproc
.else
;; Copies the background's pattern to <PatternWork>, through <CopyBackPatternVector>.
.proc CopyBackPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_BACK_PATTERN

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta <PatternWork,x
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    rtl
.endproc
.endif

;; Copies <PatternWork> to the pen's pattern.
.proc StorePenPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_PEN_PATTERN

    ;; Copies a word.
    NextWord:
    lda <PatternWork,x
    sta [Port],y
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    rtl
.endproc

;; Copies <PatternWork> to the background's pattern.
.proc StoreBackPattern
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_BACK_PATTERN

    ;; Copies a word.
    NextWord:
    lda <PatternWork,x
    sta [Port],y
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    rtl
.endproc

.if ROM_VERSION = 3
;; Shifts each line of <PatternWork> to the left, around, through <ShiftPatternVector>. A pattern starts at the port's
;; column 0, not at the image's edge.
;; In: Y = the pixels
;;
;; With 640 pixels a line, a pattern whose lines have 8 pixels becomes one with 16 first.
.proc ShiftPattern
    phy
    ldy #PORT_ARC_ROTATION
    lda [Port],y
    bmi HaveWork
    bit PortScb - 1
    bpl HaveWork

    ; Doubles each word, from the last one down.
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    lda <PatternWork + 14
    sta <PatternWork + 28
    sta <PatternWork + 30
    lda <PatternWork + 12
    sta <PatternWork + 24
    sta <PatternWork + 26
    lda <PatternWork + 10
    sta <PatternWork + 20
    sta <PatternWork + 22
    lda <PatternWork + 8
    sta <PatternWork + 16
    sta <PatternWork + 18
    lda <PatternWork + 6
    sta <PatternWork + 12
    sta <PatternWork + 14
    lda <PatternWork + 4
    sta <PatternWork + 8
    sta <PatternWork + 10
    lda <PatternWork + 2
    sta <PatternWork + 4
    sta <PatternWork + 6
    lda <PatternWork
    sta <PatternWork + 2
    pld

    ;; Shifts the lines, two words each.
    HaveWork:
    ply
    tya
    cmp #0
    beq Done
    asl a

    ; A pixel has two bits with 640 pixels a line, and four with 320.
    bit PortScb - 1
    bmi HaveShift
    asl a

    ;; The count of bits is there.
    HaveShift:
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line.
    NextLine:
    lda <PatternWork + 2,x
    tay
    lda <PatternWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <PatternWork,x
    tya
    sta <PatternWork + 2,x
    inx
    inx
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextLine

    ;; Returns.
    Done:
    rtl
.endproc
.elseif ROM_VERSION = 1
;; Shifts each line of <PatternWork> to the left, around, through <ShiftPatternVector>. A pattern starts at the port's
;; column 0, not at the image's edge.
;; In: Y = the pixels
.proc ShiftPattern
    tya
    cmp #0
    beq Done
    asl a
    bit PortScb - 1
    bmi Wide
    asl a
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, two words.
    NextNarrow:
    lda <PatternWork + 2,x
    tay
    lda <PatternWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <PatternWork,x
    tya
    sta <PatternWork + 2,x
    inx
    inx
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextNarrow

    ;; Returns.
    Done:
    rtl

    ;; A pixel has two bits.
    Wide:
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, a word.
    NextWide:
    ; Only the first eight words change, which is a pattern of 640 pixels a line.
    lda <PatternWork,x
    tay
    phx
    jsl RotateBitsVector
    plx
    sta <PatternWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 16
    bcc NextWide
    rtl
.endproc
.else
;; Shifts each line of <PatternWork> to the left, around, through <ShiftPatternVector>. A pattern starts at the port's
;; column 0, not at the image's edge. The first byte of an image's word is the left one, so the bytes change places
;; before and after.
;; In: Y = the pixels
.proc ShiftPattern
    bit PortScb - 1
    bpl Narrow

    ; A pixel has two bits, and a line of eight pixels is a word.
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    cpy #0
    beq Done
    ldx #14

    ;; Shifts a line.
    NextWide:
    phx
    phy
    lda <PatternWork,x
    xba

    ;; Turns the word by a pixel.
    NextWidePixel:
    tax
    asl a
    txa
    rol a
    tax
    asl a
    txa
    rol a
    dey
    bne NextWidePixel
    ply
    plx
    xba
    sta <PatternWork,x
    dex
    dex
    bpl NextWide

    ;; Returns.
    Done:
    pld
    rtl

    ;; A pixel has four bits, and a line of eight pixels is two words.
    Narrow:
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    cpy #0
    beq NarrowDone
    ldx #28

    ;; Shifts a line.
    NextNarrow:
    phy
    lda <PatternWork,x
    xba
    sta <PatternWork,x
    lda <PatternWork + 2,x
    xba
    sta <PatternWork + 2,x

    ;; Turns the two words by a pixel.
    NextNarrowPixel:
    lda <PatternWork + 2,x
    asl a
    rol <PatternWork,x
    rol <PatternWork + 2,x
    lda <PatternWork + 2,x
    asl a
    rol <PatternWork,x
    rol <PatternWork + 2,x
    lda <PatternWork + 2,x
    asl a
    rol <PatternWork,x
    rol <PatternWork + 2,x
    lda <PatternWork + 2,x
    asl a
    rol <PatternWork,x
    rol <PatternWork + 2,x
    dey
    bne NextNarrowPixel
    lda <PatternWork,x
    xba
    sta <PatternWork,x
    lda <PatternWork + 2,x
    xba
    sta <PatternWork + 2,x
    ply
    dex
    dex
    dex
    dex
    bpl NextNarrow

    ;; Returns.
    NarrowDone:
    pld
    rtl
.endproc
.endif

;; Makes <MaskWork> the pen's mask with a pixel's bits for each bit, shifted for the image's left edge, through
;; <PreparePenMaskVector>.
.proc PreparePenMask
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    bpl Prepare
    tay
    and #PORT_MASK_READY
    bne Ready
    tya
    ora #PORT_MASK_READY
    sta <PortKnown,x

    ;; Copies the mask, and expands and shifts it.
    Prepare:
.endif
    jsl CopyPenMaskVector
    jsl ExpandPenMaskVector
    lda BoundsLeft
    and #7
    jsl ShiftPenMaskVector
.if ROM_VERSION = 3

    ;; It is ready.
    Ready:
.endif
    rtl
.endproc

;; Copies the caller's mask to <MaskWork>.
;; In: 12,s = the address of the mask, a long
.proc ReadPenMask
    ;; The address of the caller's mask.
    Mask = $0C

    lda Mask,s
    sta Work
    lda Mask + 1,s
    sta Work + 1
    ldy #0
    ldx #QUICKDRAW_PAGE_1

    ;; Copies a word.
    NextWord:
    lda [Work],y
    sta <MaskWork,x
    inx
    inx
    iny
    iny
    cpy #8
    bcc NextWord
    rtl
.endproc

;; Copies <MaskWork> to the caller's mask.
;; In: 12,s = the address of the mask, a long
.proc WritePenMask
    ;; The address for the mask.
    Mask = $0C

    lda Mask,s
    sta Work
    lda Mask + 1,s
    sta Work + 1
    ldy #0
    ldx #QUICKDRAW_PAGE_1

    ;; Copies a word.
    NextWord:
    lda <MaskWork,x
    sta [Work],y
    inx
    inx
    iny
    iny
    cpy #8
    bcc NextWord
    rtl
.endproc

;; Copies <MaskWork> to the pen's mask.
.proc StorePenMask
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_PEN_MASK

    ;; Copies a word.
    NextWord:
    lda <MaskWork,x
    sta [Port],y
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 8
    bcc NextWord
    rtl
.endproc

;; Copies the pen's mask to <MaskWork>, through <CopyPenMaskVector>.
.proc CopyPenMask
    ldx #QUICKDRAW_PAGE_1
    ldy #PORT_PEN_MASK

    ;; Copies a word.
    NextWord:
    lda [Port],y
    sta <MaskWork,x
    iny
    iny
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 8
    bcc NextWord
    rtl
.endproc

;; Gives each bit of <MaskWork> all the bits of its pixel, through <ExpandPenMaskVector>, from the last byte to the
;; first.
.proc ExpandPenMask
    bit PortScb - 1
    bpl Narrow
    jmp Wide

    ;; A pixel has four bits, so a byte becomes two words.
    Narrow:
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    ldx #7

    ;; Expands a byte.
    NextNarrow:
    lda <MaskWork,x
    jsr ExpandNarrow
    dex
    bpl NextNarrow
    pld
    rtl

    ;; Writes the long of byte X's bits.
    ExpandNarrow:
    phx
    tay
    txa
    asl a
    asl a
    pha
    tya
    and #$00FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks320 + 2,x
    tay
    lda l:FIRMWARE_BANK + PixelMasks320,x
    plx
    sta <MaskWork,x
    inx
    inx
    tya
    sta <MaskWork,x
    plx
    rts

    ;; A pixel has two bits, so a byte becomes a word.
    Wide:
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    ldx #7

    ;; Expands a byte.
    NextWide:
    lda <MaskWork,x
    jsr ExpandWide
    dex
    bpl NextWide
    pld
    rtl

    ;; Writes the word of byte X's bits.
    ExpandWide:
    phx
    tay
    txa
    asl a
    pha
    tya
    and #$00FF
    asl a
    tax
    lda l:FIRMWARE_BANK + PixelMasks640,x
    plx
    sta <MaskWork,x
    plx
    rts
.endproc

.if ROM_VERSION = 3
;; Shifts each line of <MaskWork> to the left, around, through <ShiftPenMaskVector>.
;; In: A = the pixels
;;
;; With 640 pixels a line, the mask's lines of 8 pixels become 16 first, but not in a port with <WIDE_PATTERNS>.
.proc ShiftPenMask
    pha
    ldy #PORT_ARC_ROTATION
    lda [Port],y
    bmi HaveWork
    bit PortScb - 1
    bpl HaveWork

    ; Doubles each word, from the last one down.
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    lda <MaskWork + 14
    sta <MaskWork + 28
    sta <MaskWork + 30
    lda <MaskWork + 12
    sta <MaskWork + 24
    sta <MaskWork + 26
    lda <MaskWork + 10
    sta <MaskWork + 20
    sta <MaskWork + 22
    lda <MaskWork + 8
    sta <MaskWork + 16
    sta <MaskWork + 18
    lda <MaskWork + 6
    sta <MaskWork + 12
    sta <MaskWork + 14
    lda <MaskWork + 4
    sta <MaskWork + 8
    sta <MaskWork + 10
    lda <MaskWork + 2
    sta <MaskWork + 4
    sta <MaskWork + 6
    lda <MaskWork
    sta <MaskWork + 2
    pld

    ;; Shifts the lines, two words each.
    HaveWork:
    pla
    beq Done
    asl a

    ; A pixel has two bits with 640 pixels a line, and four with 320.
    bit PortScb - 1
    bmi HaveShift
    asl a

    ;; The count of bits is there.
    HaveShift:
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line.
    NextLine:
    lda <MaskWork + 2,x
    tay
    lda <MaskWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <MaskWork,x
    tya
    sta <MaskWork + 2,x
    inx
    inx
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextLine

    ;; Returns.
    Done:
    rtl
.endproc
.elseif ROM_VERSION = 1
;; Shifts each line of <MaskWork> to the left, around, through <ShiftPenMaskVector>.
;; In: A = the pixels
.proc ShiftPenMask
    cmp #0
    beq Done
    asl a
    bit PortScb - 1
    bmi Wide
    asl a
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, two words.
    NextNarrow:
    lda <MaskWork + 2,x
    tay
    lda <MaskWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <MaskWork,x
    tya
    sta <MaskWork + 2,x
    inx
    inx
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextNarrow

    ;; Returns.
    Done:
    rtl

    ;; A pixel has two bits.
    Wide:
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, a word.
    NextWide:
    lda <MaskWork,x
    tay
    phx
    jsl RotateBitsVector
    plx
    sta <MaskWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 16
    bcc NextWide
    rtl
.endproc
.else
;; Turns lines of <MaskWork> to the right, around, through <ShiftPenMaskVector>.
;;
;; A bug of Apple's: only the first two lines change, they turn the wrong way, and each pixel counts as two bits with
;; 320 pixels a line too.
;; In: A = the pixels
.proc ShiftPenMask
    cmp #0
    beq Done
    asl a
    asl a
    bit PortScb - 1
    bmi Wide
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, two words.
    NextNarrow:
    lda <MaskWork + 2,x
    tay
    lda <MaskWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <MaskWork,x
    tya
    sta <MaskWork + 2,x
    inx
    inx
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 8
    bcc NextNarrow

    ;; Returns.
    Done:
    rtl

    ; Nothing comes here.
    asl a

    ;; A pixel has two bits.
    Wide:
    sta PixelShift
    ldx #QUICKDRAW_PAGE_1

    ;; Shifts a line of eight pixels, a word.
    NextWide:
    lda <MaskWork,x
    tay
    lda <MaskWork,x
    phx
    jsl RotateBitsVector
    plx
    sta <MaskWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 4
    bcc NextWide
    rtl
.endproc
.endif

.if ROM_VERSION = 0
;; Turns the 32 bits of two words of an image to the right, around, through <RotateBitsVector>. The later ROMs turn them
;; to the left.
;; In: A = the first word, Y = the second word, PixelShift = twice the bits
;; Out: A = the first word, Y = the second word
.proc RotateBits
    ;; The second word.
    SecondWord = Work + 2

    sta Work
    sty SecondWord
    jsl FIRMWARE_BANK + ShiftCarry
    tay
    lda Work
    jsl FIRMWARE_BANK + ShiftWord
    sta Work
    lda SecondWord
    jsl FIRMWARE_BANK + ShiftCarry
    ora Work
    sta Work
    lda SecondWord
    jsl FIRMWARE_BANK + ShiftWord
    sta SecondWord
    tya
    ora SecondWord
    tay
    lda Work
    rtl
.endproc
.else
;; Turns the 32 bits of two words of an image to the left, around, through <RotateBitsVector>. The first byte of an
;; image's word is the left one, so the bytes change places before and after.
;; In: A = the first word, Y = the second word, PixelShift = the bits
;; Out: A = the first word, Y = the second word
.proc RotateBits
    xba
    sta Work
    tya
    xba
    sta Work + 2
    ldx PixelShift
    beq Done

    ;; Turns them by a bit.
    NextBit:
    lda Work + 2
    asl a
    rol Work
    rol Work + 2
    dex
    bne NextBit

    ;; Gives the words.
    Done:
    lda Work + 2
    xba
    tay
    lda Work
    xba
    rtl
.endproc
.endif
