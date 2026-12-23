; retrocore: style=strict
;; The definition procedure of windows: the frame, its regions and its controls.

;; Handles a message to a window, as the definition procedure that comes with the tool set. The caller pushes room for
;; a long result, the pointer to the tool set's block, the message, the pointer to the window's record and a long
;; word, and the routine takes the last four away.
;; Out: A = 0, or an error, or any number for a message that it doesn't know, carry = set if A isn't 0
.proc WindowDefinition
    ;; The pointer to the window's color table.
    Colors = $01

    ;; A rectangle: its top.
    WholeTop = $05

    ;; Its left side.
    WholeLeft = $07

    ;; Its bottom.
    WholeBottom = $09

    ;; Its right side.
    WholeRight = $0B

    ;; Another rectangle: its top.
    PartTop = $0D

    ;; Its left side.
    PartLeft = $0F

    ;; Its bottom.
    PartBottom = $11

    ;; Its right side.
    PartRight = $13

    ;; A long word, or two words: the first one.
    FirstLow = $15

    ;; The second one.
    FirstHigh = $17

    ;; The bits of the frame.
    FrameBits = $19

    ;; The caller's direct page.
    CallerPage = $3B

    ;; The return address: its low word.
    ReturnLow = $3D

    ;; Its two high bytes.
    ReturnHigh = $3E

    ;; The long word.
    Argument = $40

    ;; The pointer to the window's record.
    ItsWindow = $44

    ;; The message.
    MessageNumber = $48

    ;; The pointer to the tool set's own block.
    Globals = $4A

    ;; The result: its low word.
    AnswerLow = $4E

    ;; Its high word.
    AnswerHigh = $50

    jsr BeginDefinition
    lda MessageNumber
    cmp #WINDOW_MESSAGES
    bcs EndMessage
    asl a
    tax
    jsr (WindowMessages,x)
    sta AnswerLow
    stx AnswerHigh
    bcs EndMessage
    ldy #0

    ;; Moves the return address over the parameters.
    EndMessage:
    brl EndDefinition
.endproc

;; The routines of the messages, from <WINDOW_MESSAGE_DRAW> on.
WindowMessages:
    .word DrawWindowFrame
    .word HitWindowFrame
    .word FindWindowRegions
    .word InitializeWindow
    .word DisposeWindow
    .word AnswerDrag
    .word AnswerGrow
    .word AnswerSize
    .word AnswerPosition
    .word AnswerBehind
    .word HandleCall

;; The message that draws the frame, or a part of it.
.proc DrawWindowFrame
    lda WindowDefinition::Argument
    asl a
    tax
    jmp (FrameParts,x)
.endproc

;; The routines for the parts: all of the frame, the title bar with the close box or the zoom box highlighted or not,
;; and <DRAW_OTHER>.
FrameParts:
    .word DrawWholeFrame
    .word DrawCloseBox
    .word DrawZoomBox
    .word DrawOtherPart

;; Draws the frame and the controls that it has.
.proc DrawWholeFrame
    jsr LoadFrameColors
    ldy #0
    jsr SetFramePen
    jsr LoadWholeWindow
    jsr PushPenSize
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    jsr DrawPartFrame
    ldy #WINDOW_FRAME_CONTROLS + 1
    lda [WindowDefinition::ItsWindow],y
    beq HasNoControls
    jsr PushPort
    ldx #TOOL_DRAW_CONTROLS
    jsl ToolDispatcher

    ;; Unlocks the color table.
    HasNoControls:
    jsr UnlockFrameColors
    clc
    rts
.endproc

;; Has the close box be highlighted if the high word of the message's long word is negative, or not be any more.
.proc DrawCloseBox
    ;; The high word: $FFFF to have the box be highlighted, and 0 for not.
    HasMouse = $42

    ;; The part to highlight, or 0, in the same place.
    ShownPart = $42

    lda #FRAME_PART_CLOSE

    ;; A has the part.
    ShowBox:
    ldx HasMouse
    bmi HasPart
    lda #0

    ;; A has the part, or 0 for none.
    HasPart:
    sta ShownPart
    lda #FRAME_KIND_TITLE
    jsr FindFrameControl
    bcs Exit
    pei (ShownPart)
    phx
    pha
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    clc
    rts
.endproc

;; Does the same for the zoom box.
.proc DrawZoomBox
    lda #FRAME_PART_ZOOM
    bra DrawCloseBox::ShowBox
.endproc

;; Draws nothing: the frame has no other part.
.proc DrawOtherPart
    clc
    rts
.endproc

;; The message that asks for the part at a place in the frame. The place is in the port's own coordinates.
.proc HitWindowFrame
    ;; The place's column.
    HitColumn = $42

    lda #FOUND_FRAME
    ldy #WINDOW_FRAME_CONTROLS + 1
    lda [WindowDefinition::ItsWindow],y
    beq HasPart
    jsr PushArgument
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    pha
    lda #WindowDefinition::FirstLow
    jsr PushVariable & $FFFF
    pei (HitColumn)
    pei (WindowDefinition::Argument)
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    lda #FOUND_FRAME
    plx
    beq HasPart
    lda #FOUND_CLOSE
    cpx #FRAME_PART_CLOSE
    beq HasPart
    lda #FOUND_ZOOM
    cpx #FRAME_PART_ZOOM
    beq HasPart
    pha
    pha
    pei (WindowDefinition::FirstHigh)
    pei (WindowDefinition::FirstLow)
    ldx #TOOL_GET_CTL_REF_CON
    jsl ToolDispatcher
    pla
    plx
    lda FIRMWARE_BANK + FrameKindParts,x
    cmp #FOUND_DRAG
    bne HasPart
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_CAN_MOVE
    bne CanDrag
    lda #FOUND_FRAME
    bra HasPart

    ;; It is the title bar of a window that the user can drag.
    CanDrag:
    lda #FOUND_DRAG

    ;; A has the part.
    HasPart:
    clc
    rts
.endproc

;; The parts for the controls of the frame, by their kind.
FrameKindParts:
    .word FOUND_DRAG, FOUND_INFO, FOUND_FRAME, FOUND_FRAME, FOUND_GROW

;; The message for a new window: copies the parameters of <NewWindow> to its record.
.proc InitializeWindow
    ;; The pointer to the parameters.
    Parameters = $40

    ; The record has these in the same order. The words go to the record with the bits that it has already.
    ldy #WINDOW_FRAME
    ldx #PARAMETERS_FRAME

    ;; The next word.
    NextWord:
    phy
    txy
    lda [Parameters],y
    ply
    ora [WindowDefinition::ItsWindow],y
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    inx
    inx
    cpx #$3A
    bne NextWord
    ldy #WINDOW_ORIGIN_MASK
    lda #$FFFF
    sta [WindowDefinition::ItsWindow],y
    ldy #PARAMETERS_REFERENCE
    ldx #WINDOW_REFERENCE + 2
    jsr CopyParameter
    ldy #PARAMETERS_CONTENT_DRAW
    ldx #WINDOW_CONTENT_DRAW + 2
    jsr CopyParameter
    ldy #WINDOW_DATA_HEIGHT
    lda [WindowDefinition::ItsWindow],y
    and #DATA_SIZE_MASK
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    and #DATA_SIZE_MASK
    sta [WindowDefinition::ItsWindow],y
.endproc

;; The message that finds the window's regions, and makes the controls of its frame.
.proc FindWindowRegions
    ;; The pointer to the port: its low word.
    PortLow = $1B

    ;; Its high word.
    PortHigh = $1D

    ;; The height of the content.
    ContentHeight = $23

    ;; Its width.
    ContentWidth = $25

    jsr LoadContentPlace
    jsr CopyWhole
    lda WindowDefinition::PartBottom
    sec
    sbc WindowDefinition::PartTop
    sta ContentHeight
    lda WindowDefinition::PartRight
    sec
    sbc WindowDefinition::PartLeft
    sta ContentWidth
    ldy #WINDOW_CONTENT + 2
    jsr PushRecordLong
    jsr PushPart
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    sta WindowDefinition::FrameBits
    and #FRAME_SIZE_BOX | FRAME_BOTTOM_BAR | FRAME_RIGHT_BAR
    beq HasBarSizes
    pha
    pha
    ldx #TOOL_GROW_SIZE
    jsl ToolDispatcher
    pla
    sta WindowDefinition::FirstLow
    pla
    sta WindowDefinition::FirstHigh

    ;; FirstLow and FirstHigh have the height and the width of a scroll bar.
    HasBarSizes:
    jsr PushPart

    ; The frame is around the content.
    ldy #GLOBALS_LINE_WIDTH
    lda [WindowDefinition::Globals],y
    eor #$FFFF
    inc a
    pha
    pea $FFFF
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    lda WindowDefinition::FrameBits
    bpl CheckInfoBar
    ldy #GLOBALS_TITLE_HEIGHT
    lda WindowDefinition::PartTop
    sec
    sbc [WindowDefinition::Globals],y
    inc a
    sta WindowDefinition::PartTop

    ;; Has it an information bar?
    CheckInfoBar:
    lda WindowDefinition::FrameBits
    and #FRAME_INFO_BAR
    beq CheckRightBar
    lda WindowDefinition::PartTop
    ldy #WINDOW_INFO_HEIGHT
    sec
    sbc [WindowDefinition::ItsWindow],y
    inc a
    sta WindowDefinition::PartTop

    ;; Has it a scroll bar at the right?
    CheckRightBar:
    lda WindowDefinition::FrameBits
    and #FRAME_RIGHT_BAR
    beq CheckBottomBar
    lda WindowDefinition::PartRight
    clc
    adc WindowDefinition::FirstHigh
    ldy #GLOBALS_LINE_WIDTH
    sec
    sbc [WindowDefinition::Globals],y
    sta WindowDefinition::PartRight

    ;; Has it one at the bottom?
    CheckBottomBar:
    lda WindowDefinition::FrameBits
    and #FRAME_BOTTOM_BAR
    beq StoreWhole
    lda WindowDefinition::PartBottom
    clc
    adc WindowDefinition::FirstLow
    dec a
    sta WindowDefinition::PartBottom

    ;; Stores the region of all of the window.
    StoreWhole:
    ldy #WINDOW_STRUCTURE + 2
    jsr PushRecordLong
    jsr PushPart
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta PortLow
    pla
    sta PortHigh
    lda WindowDefinition::FrameBits
    and #FRAME_WITH_CONTROLS
    bne MakeControls
    brl FindLimits

    ;; Makes the controls of the frame anew.
    MakeControls:
    pei (PortHigh)
    pei (PortLow)
    ldx #TOOL_KILL_CONTROLS
    jsl ToolDispatcher
    jsr PutAtOrigin
    lda WindowDefinition::FrameBits
    and #FRAME_TITLE_BAR
    bne MakeTitleBar

    ; Lines of two parts of the frame are at the same place.
    inc WindowDefinition::PartTop
    bra CheckInfoControl

    ;; Makes the title bar.
    MakeTitleBar:
    ldy #GLOBALS_TITLE_HEIGHT
    lda [WindowDefinition::Globals],y
    sta WindowDefinition::PartBottom
    jsr MeasureTitle
    pha
    pha
    pei (PortHigh)
    pei (PortLow)
    jsr PushPart
    pei (WindowDefinition::ItsWindow + 2)
    pei (WindowDefinition::ItsWindow)
    lda WindowDefinition::FrameBits
    and #FRAME_CLOSE_BOX | FRAME_ZOOM_BOX

    ; The title is the pointer to the window's record, and the flags have the two boxes.
    xba
    pha
    pha
    pha
    pha
    pea FIRMWARE_BANK >> 16
    pea TitleBarDefinition & $FFFF
    pea FRAME_KIND_TITLE
    pha
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    pla
    lda WindowDefinition::PartBottom
    sta WindowDefinition::PartTop
    lda WindowDefinition::WholeBottom
    sta WindowDefinition::PartBottom

    ;; Has the frame an information bar?
    CheckInfoControl:
    lda WindowDefinition::FrameBits
    and #FRAME_INFO_BAR
    beq CheckRightControl
    dec WindowDefinition::PartTop
    ldy #WINDOW_INFO_HEIGHT
    lda [WindowDefinition::ItsWindow],y
    clc
    adc WindowDefinition::PartTop
    sta WindowDefinition::PartBottom
    pha
    pha
    pei (PortHigh)
    pei (PortLow)
    jsr PushPart
    pei (WindowDefinition::ItsWindow + 2)
    pei (WindowDefinition::ItsWindow)
    lda #0
    pha
    pha
    pha
    pha
    pea FIRMWARE_BANK >> 16
    pea InfoBarDefinition & $FFFF
    pea FRAME_KIND_INFO
    pha
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    pla
    lda WindowDefinition::PartBottom
    sta WindowDefinition::PartTop
    lda WindowDefinition::WholeBottom
    sta WindowDefinition::PartBottom

    ;; Has it a scroll bar at the right?
    CheckRightControl:
    lda WindowDefinition::FrameBits
    and #FRAME_RIGHT_BAR
    beq CheckSizeBox
    dec WindowDefinition::PartTop
    lda WindowDefinition::PartRight
    sec
    sbc WindowDefinition::FirstHigh
    sta WindowDefinition::PartLeft
    lda WindowDefinition::FrameBits
    and #FRAME_SIZE_BOX | FRAME_BOTTOM_BAR
    beq MakeRightBar
    lda WindowDefinition::PartBottom
    sec
    sbc WindowDefinition::FirstLow
    inc a
    sta WindowDefinition::PartBottom

    ;; It ends at the size box or the other bar, if there is one.
    MakeRightBar:
    pha
    pha
    pei (PortHigh)
    pei (PortLow)
    jsr PushPart
    pha
    pha
    pea SCROLL_VERTICAL_FLAGS
    ldy #WINDOW_ORIGIN_LINE
    lda [WindowDefinition::ItsWindow],y
    pha
    pei (ContentHeight)
    ldy #WINDOW_DATA_HEIGHT
    lda [WindowDefinition::ItsWindow],y
    pha
    lda #0
    pea SCROLL_ROM
    pha
    pea FRAME_KIND_RIGHT_BAR
    pha
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    plx
    jsr KeepBarValue

    ;; Has it a size box?
    CheckSizeBox:
    lda WindowDefinition::FrameBits
    and #FRAME_SIZE_BOX
    beq CheckBottomControl
    lda WindowDefinition::WholeRight
    sta WindowDefinition::PartRight
    sec
    sbc WindowDefinition::FirstHigh
    sta WindowDefinition::PartLeft
    lda WindowDefinition::WholeBottom
    sta WindowDefinition::PartBottom
    sec
    sbc WindowDefinition::FirstLow
    sta WindowDefinition::PartTop
    pha
    pha
    pei (PortHigh)
    pei (PortLow)
    jsr PushPart
    lda #0
    pha
    pha
    pha
    pha
    pha
    pha
    pea SIZE_BOX_ROM
    pha
    pea FRAME_KIND_SIZE_BOX
    pha
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    pla

    ;; Has it a scroll bar at the bottom?
    CheckBottomControl:
    lda WindowDefinition::FrameBits
    and #FRAME_BOTTOM_BAR
    beq FindLimits
    lda WindowDefinition::WholeBottom
    sta WindowDefinition::PartBottom
    sec
    sbc WindowDefinition::FirstLow
    sta WindowDefinition::PartTop
    lda WindowDefinition::WholeLeft
    sta WindowDefinition::PartLeft
    lda WindowDefinition::WholeRight
    sta WindowDefinition::PartRight
    lda WindowDefinition::FrameBits
    and #FRAME_SIZE_BOX | FRAME_RIGHT_BAR
    beq MakeBottomBar
    lda WindowDefinition::PartRight
    sec
    sbc WindowDefinition::FirstHigh
    ldy #GLOBALS_LINE_WIDTH
    clc
    adc [WindowDefinition::Globals],y
    sta WindowDefinition::PartRight

    ;; It ends at the size box or the other bar too.
    MakeBottomBar:
    pha
    pha
    pei (PortHigh)
    pei (PortLow)
    jsr PushPart
    pha
    pha
    pea SCROLL_HORIZONTAL_FLAGS
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    pha
    pei (ContentWidth)
    ldy #WINDOW_DATA_WIDTH
    lda [WindowDefinition::ItsWindow],y
    pha
    lda #0
    pea SCROLL_ROM
    pha
    pea FRAME_KIND_BOTTOM_BAR
    pha
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    plx
    jsr KeepBarValue

    ;; Finds the greatest sizes for a window that has none.
    FindLimits:
    ldy #WINDOW_STRUCTURE
    jsr LoadHandleBox
    jsr CopyWhole

    ; The sizes of the content, and what the frame has more than it.
    ldy #WINDOW_CONTENT
    jsr LoadHandleBox
    ldx #2

    ;; The width, and then the height.
    NextSize:
    lda WindowDefinition::WholeBottom,x
    sec
    sbc WindowDefinition::WholeTop,x
    sta WindowDefinition::WholeBottom,x
    lda WindowDefinition::PartBottom,x
    sec
    sbc WindowDefinition::PartTop,x
    sbc WindowDefinition::WholeBottom,x
    sta WindowDefinition::PartBottom,x
    lda WindowDefinition::WholeTop,x
    sec
    sbc WindowDefinition::PartTop,x
    sta WindowDefinition::PartTop,x
    dex
    dex
    bpl NextSize
    jsr LoadDesktopRoom
    ldx #2

    ;; The room on the desktop for the content.
    NextRoom:
    lda WindowDefinition::WholeBottom,x
    sec
    sbc WindowDefinition::WholeTop,x
    sbc WindowDefinition::PartBottom,x
    sta WindowDefinition::PartBottom,x
    dex
    dex
    bpl NextRoom
    ldy #WINDOW_GROW_HEIGHT
    lda [WindowDefinition::ItsWindow],y
    bne HasGrowHeight
    lda WindowDefinition::PartBottom
    sta [WindowDefinition::ItsWindow],y

    ;; It has the greatest height.
    HasGrowHeight:
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    bne HasGrowWidth
    lda WindowDefinition::PartRight
    sta [WindowDefinition::ItsWindow],y

    ;; It has the greatest width. Has it a rectangle for the zoom box?
    HasGrowWidth:
    ldy #WINDOW_ZOOM + 4
    lda [WindowDefinition::ItsWindow],y
    bne Exit
    lda WindowDefinition::WholeTop
    clc
    adc WindowDefinition::PartTop
    ldy #WINDOW_ZOOM
    sta [WindowDefinition::ItsWindow],y
    adc WindowDefinition::PartBottom
    ldy #WINDOW_ZOOM + 4
    sta [WindowDefinition::ItsWindow],y
    lda WindowDefinition::WholeLeft
    clc
    adc WindowDefinition::PartLeft
    ldy #WINDOW_ZOOM + 2
    sta [WindowDefinition::ItsWindow],y
    adc WindowDefinition::PartRight
    ldy #WINDOW_ZOOM + 6
    sta [WindowDefinition::ItsWindow],y

    ;; Returns.
    Exit:
    clc
    rts
.endproc

;; Stores the value of a new scroll bar also as the one that the content was scrolled to.
;; In: A = the low word of the control's handle, X = its high word
.proc KeepBarValue
    ;; The control's handle, and then the pointer to its record.
    Bar = $1F

    sta Bar
    stx Bar + 2
    ldy #2
    lda [Bar],y
    tay
    lda [Bar]
    sta Bar
    sty Bar + 2
    ldy #CONTROL_VALUE
    lda [Bar],y
    ldy #FRAME_CONTROL_KNOWN_VALUE
    sta [Bar],y
    rts
.endproc

;; Copies a long word of the parameters to the window's record.
;; In: Y = its place, X = the place for its high word
.proc CopyParameter
    lda [WindowDefinition::Argument],y
    pha
    iny
    iny
    lda [WindowDefinition::Argument],y
    txy
    sta [WindowDefinition::ItsWindow],y
    dey
    dey
    pla
    sta [WindowDefinition::ItsWindow],y
    rts
.endproc

;; Stores the width of the window's title.
.proc MeasureTitle
    pha
    jsr PushWindowTitle
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    pla
    ldy #WINDOW_TITLE_WIDTH
    sta [WindowDefinition::ItsWindow],y
    brl UnlockWindowTitle
.endproc

;; The message for a window that goes away: frees the title and the color table if they have handles.
.proc DisposeWindow
    ldy #WINDOW_TITLE + 2
    lda [WindowDefinition::ItsWindow],y
    bpl CheckColors
    jsr DisposeLong

    ;; Has the color table one?
    CheckColors:
    ldy #WINDOW_COLORS + 2
    lda [WindowDefinition::ItsWindow],y
    bpl Exit
    jsr DisposeLong

    ;; Returns.
    Exit:
    bra AnswerDrag
.endproc

;; Frees a handle in the window's record.
;; In: A = its high word with bit 31, Y = the place of that
.proc DisposeLong
    and #$FFFF - HANDLE_FLAG
    pha
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rts
.endproc

;; The message that asks for the routine that draws the outline while the window is dragged: the usual one does.
;; Out: A = 0, X = 0
.proc AnswerDrag
    lda #0
    tax
    clc
    rts
.endproc

;; The message to draw the outline while the window's size is dragged: the usual one does.
;; Out: A = 0, X = 0
.proc AnswerGrow
    lda #0
    tax
    clc
    rts
.endproc

;; The message for the size of the record: gives the pointer to it with bit 31 if the parameters have one, after
;; clearing it. The size is what this definition procedure adds to the Window Manager's own part.
;; Out: A = the size, or the low word of the pointer, X = 0, or its high word, carry = set for an error, Y = the error
.proc AnswerSize
    ;; The pointer to the record.
    RecordOnStack = $03

    ;; The pointer to the parameters.
    Parameters = $40

    lda [Parameters]
    cmp #PARAMETERS_BYTES
    beq IsRightSize
    ldy #ERROR_PARAMETERS
    sec
    rts

    ;; The parameters have the right size.
    IsRightSize:
    ldy #PARAMETERS_STORAGE + 1
    lda [Parameters],y
    beq HasNoRecord
    iny
    lda [Parameters],y
    ora #HANDLE_FLAG
    tax
    dey
    dey
    lda [Parameters],y
    phx

    ; The pointer is on the stack, where the direct page is for this.
    pha
    phd
    tsc
    tcd
    ldy #WINDOW_RECORD_LAST
    lda #0

    ;; The next word, from the end.
    ClearWord:
    sta [RecordOnStack],y
    dey
    dey
    bpl ClearWord
    sta [RecordOnStack]
    pld
    pla
    plx
    clc
    rts

    ;; The Window Manager makes the block.
    HasNoRecord:
    lda #STANDARD_RECORD_MORE
    ldx #0
    clc
    rts
.endproc

;; The message for the pointer to the window's rectangle: it is in the parameters.
;; Out: A = its low word, X = its high word
.proc AnswerPosition
    ;; The high word of the pointer to them.
    ParametersHigh = $42

    ldx ParametersHigh
    lda WindowDefinition::Argument
    clc
    adc #PARAMETERS_POSITION
    bcc Exit
    inx

    ;; Returns.
    Exit:
    clc
    rts
.endproc

;; The message for the window to put it behind: it is in the parameters.
;; Out: A = the low word of the pointer, X = its high word
.proc AnswerBehind
    ;; The pointer to the parameters.
    Parameters = $40

    ldy #PARAMETERS_BEHIND + 2
    lda [Parameters],y
    tax
    dey
    dey
    lda [Parameters],y
    clc
    rts
.endproc

;; Loads the rectangle of the zoom box for a rectangle of the window. Nothing calls this.
.proc LoadZoomBox
    lda WindowDefinition::WholeRight
    sec
    sbc #10
    sta WindowDefinition::PartRight
    sec
    ldy #GLOBALS_ICON_WIDTH
    sbc [WindowDefinition::Globals],y
    sta WindowDefinition::PartLeft
    bra LoadCloseBox::HasSides
.endproc

;; Loads the rectangle of the close box. Nothing calls this either.
.proc LoadCloseBox
    lda #10
    sta WindowDefinition::PartLeft
    clc
    ldy #GLOBALS_ICON_WIDTH
    adc [WindowDefinition::Globals],y
    sta WindowDefinition::PartRight

    ;; Both boxes have the same top and the same height.
    HasSides:
    lda #2
    sta WindowDefinition::PartTop
    clc
    ldy #GLOBALS_ICON_HEIGHT
    adc [WindowDefinition::Globals],y
    sta WindowDefinition::PartBottom
    rts
.endproc
