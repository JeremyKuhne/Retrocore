; retrocore: style=strict
;; The definition procedure of alerts, which have a frame without controls, and routines that <WindowDefinition> uses
;; too.

;; Handles a message to an alert, as <WindowDefinition> does for other windows.
;; Out: A = 0, or an error, carry = set for an error
.proc AlertDefinition
    jsr BeginDefinition
    lda WindowDefinition::MessageNumber
    cmp #WINDOW_MESSAGES
    bcs NoError
    asl a
    tax
    jsr (AlertMessages,x)
    sta WindowDefinition::AnswerLow
    stx WindowDefinition::AnswerHigh
    bcs EndAlertMessage

    ;; There is no error.
    NoError:
    ldy #0

    ;; Moves the return address over the parameters.
    EndAlertMessage:
    brl EndDefinition
.endproc

;; The routines of the messages, from <WINDOW_MESSAGE_DRAW> on.
AlertMessages:
    .word DrawAlertFrame
    .word HitAlert
    .word FindAlertRegions
    .word InitializeAlert
    .word DisposeWindow
    .word AnswerNothing
    .word AnswerNothing
    .word AnswerSize
    .word AnswerPosition
    .word AnswerBehind
    .word HandleCall

;; The message that draws the frame: three frames, one in the other. The outer one is the thinnest.
.proc DrawAlertFrame
    ;; Not 0 for the active window. Nothing uses it.
    IsActive = $17

    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    sta WindowDefinition::FirstLow
    and #FRAME_HIGHLIGHTED
    sta IsActive
    jsr LoadFrameColors
    ldy #0
    jsr SetFramePen
    jsr LoadWholeWindow

    ; The first frame has 1 line and 2 columns.
    jsr PushPart
    jsr LoadPenSize
    inc a
    pha
    ldy #GLOBALS_SCREEN_640
    lda [WindowDefinition::Globals],y
    beq HasWidth
    pla
    dec a
    pha

    ;; The width is on the stack.
    HasWidth:
    pla
    pha
    phx
    pha
    phx
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    jsr DrawPartFrame
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ldy #WINDOW_COLORS_SIZE_BOX + 1
    jsr SetFramePen

    ; The second one has 2 lines, and columns to match.
    jsr PushPart
    jsr LoadPenSize
    asl a
    inc a
    inx
    pha
    phx
    pha
    phx
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    jsr DrawPartFrame
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ldy #WINDOW_COLORS_INFO_BAR + 1
    jsr SetFramePen
    jsr DrawPartFrame
    jsr UnlockFrameColors
    clc
    rts
.endproc

;; The message that asks for the part at a place: the content, or a place to drag the alert at if that can be.
;; Out: A = the part
.proc HitAlert
    pha
    lda #WindowDefinition::Argument
    jsr PushVariable & $FFFF
    ldy #WINDOW_CONTENT + 2
    jsr PushRecordLong
    ldx #TOOL_PT_IN_RGN
    jsl ToolDispatcher
    pla
    beq InFrame
    lda #FOUND_CONTENT
    clc
    rts

    ;; It is in the frame.
    InFrame:
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_CAN_MOVE
    bne CanDrag
    lda #FOUND_FRAME
    clc
    rts

    ;; The user can drag the alert.
    CanDrag:
    lda #FOUND_DRAG
    clc
    rts
.endproc

;; The message for a new alert: copies the parameters of <NewWindow> to the window's record.
;; Out: carry = set for parameters of a wrong size, Y = the error
.proc InitializeAlert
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
    ldy #PARAMETERS_REFERENCE
    ldx #WINDOW_REFERENCE + 2
    jsr CopyParameter
    ldy #PARAMETERS_CONTENT_DRAW
    ldx #WINDOW_CONTENT_DRAW + 2
    jsr CopyParameter
.endproc

;; The message that finds the window's regions.
.proc FindAlertRegions
    jsr LoadContentPlace
    ldy #WINDOW_CONTENT + 2
    jsr PushRecordLong
    jsr PushWhole
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    jsr PushWhole
    ldx #$FFF8
    ldy #GLOBALS_SCREEN_640
    lda [WindowDefinition::Globals],y
    beq HasWidth
    ldx #$FFF4

    ;; The frame has 5 lines, and 8 columns or 12 on a wide screen.
    HasWidth:
    phx
    pea $FFFB
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ldy #WINDOW_STRUCTURE + 2
    jsr PushRecordLong
    jsr PushWhole
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    clc
    rts
.endproc

;; The message to draw the outline while the alert or its size is dragged: the usual one does.
;; Out: A = 0, X = 0
.proc AnswerNothing
    lda #0
    tax
    clc
    rts
.endproc

;; Loads the rectangle around a region of the window.
;; In: Y = the place of the region's handle
.proc LoadHandleBox
    lda [WindowDefinition::ItsWindow],y
    tax
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    bra LoadDesktopRoom::LoadBox
.endproc

;; Loads the rectangle around the desktop's region.
.proc LoadDesktopRoom
    ;; The region's handle, and then the pointer to its rectangle.
    RegionPointer = $15

    pha
    pha
    pea DESKTOP_GET_REGION
    pha
    pha
    ldx #TOOL_DESKTOP
    jsl ToolDispatcher
    plx
    pla

    ;; A has the high word of the handle, and X the low one. FirstLow and FirstHigh stay.
    LoadBox:
    pei (RegionPointer + 2)
    pei (RegionPointer)
    stx RegionPointer
    sta RegionPointer + 2
    ldy #2
    lda [RegionPointer],y
    tay
    lda [RegionPointer]
    clc
    adc #REGION_BOX
    bcc HasPointer
    iny

    ;; The pointer to the rectangle is right.
    HasPointer:
    sta RegionPointer
    sty RegionPointer + 2
    ldy #6

    ;; The next word, from the end.
    NextWord:
    tyx
    lda [RegionPointer],y
    sta WindowDefinition::WholeTop,x
    dey
    dey
    bpl NextWord
    pla
    sta RegionPointer
    pla
    sta RegionPointer + 2
    rts
.endproc

;; Pushes the pointer to the rectangle in WholeTop, under the return address.
.proc PushWhole
    lda #WindowDefinition::WholeTop
    bra PushPart::PushPlace
.endproc

;; Pushes the pointer to the message's long word, under the return address.
.proc PushArgument
    lda #WindowDefinition::Argument
    bra PushPart::PushPlace
.endproc

;; Pushes the pointer to the rectangle in PartTop, under the return address.
.proc PushPart
    lda #WindowDefinition::PartTop

    ;; Pushes the pointer to the place A in the direct page.
    PushPlace:
    brl PushVariable & $FFFF
.endproc

;; Pushes a long word of the window's record, under the return address.
;; In: Y = the place of its high word
.proc PushRecordLong
    plx
    lda [WindowDefinition::ItsWindow],y
    pha
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    pha
    phx
    rts
.endproc

;; Copies the rectangle in WholeTop to PartTop.
.proc CopyWhole
    ldx #6

    ;; The next word, from the end.
    NextWord:
    lda WindowDefinition::WholeTop,x
    sta WindowDefinition::PartTop,x
    dex
    dex
    bpl NextWord
    rts
.endproc

;; Loads the pointer to the window's color table, or to the one for windows without. A table with a handle gets
;; locked.
.proc LoadFrameColors
    ldy #WINDOW_COLORS
    lda [WindowDefinition::ItsWindow],y
    tax
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    bmi IsHandle
    bne HasColors
    txy
    bne HasColors
    ldy #GLOBALS_COLORS
    lda [WindowDefinition::Globals],y
    tax
    iny
    iny
    lda [WindowDefinition::Globals],y
    bpl HasColors

    ;; It is a handle: bit 31 is set.
    IsHandle:
    stx WindowDefinition::Colors
    sta WindowDefinition::Colors + 2
    ldy #HANDLE_ATTRIBUTES
    lda [WindowDefinition::Colors],y
    ora #ATTRIBUTE_LOCKED
    sta [WindowDefinition::Colors],y
    dey
    dey
    lda [WindowDefinition::Colors],y
    pha
    lda [WindowDefinition::Colors]
    tax
    pla

    ;; X and A have the pointer.
    HasColors:
    stx WindowDefinition::Colors
    sta WindowDefinition::Colors + 2
    rts
.endproc

;; Is to unlock the color table again, if it has a handle.
;;
;; The two words of the handle are exchanged, a bug of Apple's: the table stays locked, and bit 15 of a word at another
;; address is cleared.
.proc UnlockFrameColors
    ;; The table's handle.
    Table = $15

    ldy #WINDOW_COLORS
    lda [WindowDefinition::ItsWindow],y
    tax
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    bmi IsHandle
    bne Exit
    txy
    bne Exit
    ldy #GLOBALS_COLORS
    lda [WindowDefinition::Globals],y
    tax
    iny
    iny
    lda [WindowDefinition::Globals],y
    bpl Exit

    ;; It has one.
    IsHandle:
    pei (Table + 2)
    pei (Table)
    sta Table
    stx Table + 2
    ldy #HANDLE_ATTRIBUTES
    lda [Table],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [Table],y
    pla
    sta Table
    pla
    sta Table + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the pen draw in a color of the color table.
;; In: Y = the color's place: bits 4 to 7 of the byte there
.proc SetFramePen
    lda [WindowDefinition::Colors],y
    and #$00F0
    asl a
    clc
    adc #WindowPatterns & $FFFF
    pea FIRMWARE_BANK >> 16
    pha
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    rts
.endproc

;; Draws the frame of the rectangle in PartTop.
.proc DrawPartFrame
    jsr PushPart
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Pushes the pointer to the port, under the return address.
.proc PushPort
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    plx
    ply
    phx
    pha
    phy
    rts
.endproc

;; Pushes the width and the height of a line, under the return address.
.proc PushPenSize
    jsr LoadPenSize
    ply
    pha
    phx
    phy
    rts
.endproc

;; Loads the size of a line.
;; Out: A = the width of an upright one, X = the height of the others
.proc LoadPenSize
    ldy #GLOBALS_LINE_WIDTH
    lda [WindowDefinition::Globals],y
    ldx #1
    rts
.endproc

;; Loads the rectangle around all of the window to both rectangles.
.proc LoadWholeWindow
    ldy #WINDOW_STRUCTURE
    jsr LoadHandleBox
    jsr CopyWhole
.endproc

;; Has the rectangle in PartTop start at the place 0, 0, as the frame's own port does, and copies it.
.proc PutAtOrigin
    ldx #2

    ;; The columns, and then the lines.
    NextSide:
    lda WindowDefinition::PartBottom,x
    sec
    sbc WindowDefinition::PartTop,x
    sta WindowDefinition::PartBottom,x
    sta WindowDefinition::WholeBottom,x
    stz WindowDefinition::PartTop,x
    stz WindowDefinition::WholeTop,x
    dex
    dex
    bpl NextSide
    rts
.endproc

;; Loads the rectangle of the content on the screen.
.proc LoadContentPlace
    ldy #WINDOW_BOX_TOP
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_BOUNDS_TOP
    sec
    sbc [WindowDefinition::ItsWindow],y
    sta WindowDefinition::WholeTop
    ldy #WINDOW_BOX_LEFT
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_BOUNDS_LEFT
    sec
    sbc [WindowDefinition::ItsWindow],y
    sta WindowDefinition::WholeLeft
    ldy #WINDOW_BOX_BOTTOM
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_BOUNDS_TOP
    sec
    sbc [WindowDefinition::ItsWindow],y
    sta WindowDefinition::WholeBottom
    ldy #WINDOW_BOX_RIGHT
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_BOUNDS_LEFT
    sec
    sbc [WindowDefinition::ItsWindow],y
    sta WindowDefinition::WholeRight
    rts
.endproc

;; Makes room for the variables of <WindowDefinition>.
.proc BeginDefinition
    plx
    phd
    tsc
    sec
    sbc #$3A
    tcs
    tcd
    phx
    rts
.endproc

;; Moves the return address over the parameters, and returns with the error in Y.
.proc EndDefinition
    ldx WindowDefinition::CallerPage
    lda WindowDefinition::ReturnHigh
    sta WindowDefinition::Globals + 2
    lda WindowDefinition::ReturnLow
    sta WindowDefinition::Globals + 1
    tsc
    clc
    adc #$4A
    tcs
    txa
    tcd
    tya
    cmp #1
    rtl
.endproc

;; Pushes the pointer to the window's title, under the return address. A title with a handle gets locked.
.proc PushWindowTitle
    ;; Its handle.
    TitleHandle = $15

    ldy #WINDOW_TITLE + 2
    lda [WindowDefinition::ItsWindow],y
    bpl IsPointer
    pei (TitleHandle + 2)
    pei (TitleHandle)
    sta TitleHandle + 2
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    sta TitleHandle
    ldy #HANDLE_ATTRIBUTES
    lda [TitleHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [TitleHandle],y
    dey
    dey
    lda [TitleHandle],y
    tay
    lda [TitleHandle]
    plx
    stx TitleHandle
    plx
    stx TitleHandle + 2
    plx
    phy
    pha
    phx
    rts

    ;; It is a pointer.
    IsPointer:
    brl PushRecordLong
.endproc

;; Unlocks the title again, if it has a handle.
.proc UnlockWindowTitle
    ;; Its handle.
    TitleHandle = $15

    ldy #WINDOW_TITLE + 2
    lda [WindowDefinition::ItsWindow],y
    bpl Exit
    pei (TitleHandle + 2)
    pei (TitleHandle)
    sta TitleHandle + 2
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    sta TitleHandle
    ldy #HANDLE_ATTRIBUTES
    lda [TitleHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [TitleHandle],y
    plx
    stx TitleHandle
    plx
    stx TitleHandle + 2

    ;; Returns.
    Exit:
    rts
.endproc
