; retrocore: style=strict
;; What the definition procedure of windows does for <WINDOW_MESSAGE_CALL>: setting and giving a window's values,
;; scrolling and zooming.

;; The message for a call: goes to its routine, with the call's long word in A and X. Calls of another kind, or with a
;; number that isn't known, do nothing.
;; Out: A = the low word of the result, X = its high word, carry = set for a number that isn't known, Y = 2 for that
.proc HandleCall
    ;; The pointer to the call's parameters.
    Parameters = $40

    ldy #CALL_PARAMETERS_KIND
    lda [Parameters],y
    bne Exit
    lda [Parameters]
    cmp #FRAME_CALLS
    bcs Exit
    asl a
    tax
    lda FIRMWARE_BANK + FrameCallTable,x
    pha
    ldy #CALL_PARAMETERS_LONG + 2
    lda [Parameters],y
    tax
    dey
    dey
    lda [Parameters],y

    ;; Returns, or goes to the routine.
    Exit:
    rts
.endproc

;; The addresses of the routines less 1, for the calls from <FRAME_CALL_SET_ORIGIN_MASK> on.
FrameCallTable:
    .word StoreOriginMask - 1
    .word StoreGrowLimits - 1
    .word StoreScroll - 1
    .word StorePage - 1
    .word StoreInfoReference - 1
    .word StoreInfoDraw - 1
    .word SetFrameOrigin - 1
    .word SetDataSizes - 1
    .word StoreZoom - 1
    .word StoreTitle - 1
    .word StoreColors - 1
    .word StoreFrame - 1
    .word GiveOriginMask - 1
    .word GiveGrowLimits - 1
    .word GiveScroll - 1
    .word GivePage - 1
    .word GiveInfoReference - 1
    .word GiveInfoDraw - 1
    .word GiveOrigin - 1
    .word GiveDataSize - 1
    .word GiveZoom - 1
    .word GiveTitle - 1
    .word GiveColors - 1
    .word GiveFrame - 1
    .word GiveInfoBox - 1
    .word DrawInfo - 1
    .word StartInfo - 1
    .word DrawInfo::EndInfo - 1
    .word ZoomFrame - 1
    .word StartContent - 1
    .word WindowMoves - 1
    .word ForgetZoom - 1
    .word WindowResizes - 1
    .word DoTask - 1

;; <FRAME_CALL_SET_ORIGIN_MASK>.
;; In: A = the bits
.proc StoreOriginMask
    ldy #WINDOW_ORIGIN_MASK
    sta [WindowDefinition::ItsWindow],y
    clc
    rts
.endproc

;; <FRAME_CALL_SET_GROW_LIMITS>: a limit of 0 is for the greatest size that the desktop has room for.
;; In: A = the height, X = the width
.proc StoreGrowLimits
    ldy #WINDOW_GROW_HEIGHT
    jsr StoreInfoDraw::StoreLong
    brl FindWindowRegions::FindLimits
.endproc

;; <FRAME_CALL_SET_SCROLL>.
;; In: A = the lines, X = the columns
.proc StoreScroll
    ldy #WINDOW_SCROLL_LINES
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    txa
    sta [WindowDefinition::ItsWindow],y
    clc
    rts
.endproc

;; <FRAME_CALL_SET_PAGE>.
;; In: A = the lines, X = the columns
.proc StorePage
    ldy #WINDOW_PAGE_LINES
    bra StoreInfoDraw::StoreLong
.endproc

;; <FRAME_CALL_SET_INFO_REFERENCE>.
;; In: A = the low word, X = the high word
.proc StoreInfoReference
    ldy #WINDOW_INFO_REFERENCE
    bra StoreInfoDraw::StoreLong
.endproc

;; <FRAME_CALL_SET_INFO_DRAW>.
;; In: A = the low word of the routine's address, X = its high word
.proc StoreInfoDraw
    ldy #WINDOW_INFO_DRAW

    ;; Stores A and X at the place Y of the window's record.
    StoreLong:
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    txa
    sta [WindowDefinition::ItsWindow],y
    clc
    rts
.endproc

;; <FRAME_CALL_SET_ORIGIN>: scrolls the content to the origin, or only stores it if the word after the call's long word
;; is 0.
;; In: A = the line, X = the column
.proc SetFrameOrigin
    ;; The pointer to the call's parameters.
    Parameters = $40

    sta WindowDefinition::FirstLow
    stx WindowDefinition::FirstHigh
    ldy #CALL_PARAMETERS_MORE
    lda [Parameters],y
    beq JustStore
    jsr ScrollTo
    clc
    rts

    ;; Stores it, and has the scroll bars show it.
    JustStore:
    lda WindowDefinition::FirstLow
    ldy #WINDOW_ORIGIN_LINE
    jsr StoreInfoDraw::StoreLong
    jsr ScrollTo::SetBars
    clc
    rts
.endproc

;; Scrolls the content to the origin in FirstLow and FirstHigh, and has the scroll bars show it.
.proc ScrollTo
    ;; The pointer to the record of a control.
    Bar = $1D

    ldx WindowDefinition::FirstHigh
    lda WindowDefinition::FirstLow
    jsr ScrollContent

    ;; Sets the values of the two bars.
    SetBars:
    jsr StartFrame
    lda #FRAME_KIND_BOTTOM_BAR
    jsr FindFrameControl
    bcs SetRightBar
    pei (WindowDefinition::FirstHigh)
    phx
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    jsr LoadFrameControl
    lda WindowDefinition::FirstHigh
    ldy #FRAME_CONTROL_KNOWN_VALUE
    sta [Bar],y

    ;; The bar at the right.
    SetRightBar:
    lda #FRAME_KIND_RIGHT_BAR
    jsr FindFrameControl
    bcs Finish
    pei (WindowDefinition::FirstLow)
    phx
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    jsr LoadFrameControl
    lda WindowDefinition::FirstLow
    ldy #FRAME_CONTROL_KNOWN_VALUE
    sta [Bar],y

    ;; Ends the drawing in the frame.
    Finish:
    brl EndFrameCall
.endproc

;; Finds a control of the frame.
;; In: A = its kind
;; Out: A = the low word of its handle, X = its high word, carry = set if the frame has none
.proc FindFrameControl
    ;; The control's handle: its low word.
    HandleLow = $19

    ;; Its high word.
    HandleHigh = $1B

    ;; The pointer to its record.
    Bar = $1D

    ;; The kind.
    WantedKind = $21

    sta WantedKind
    ldy #WINDOW_FRAME_CONTROLS + 2
    lda [WindowDefinition::ItsWindow],y
    tax
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    bra HasNext

    ;; Is it this one?
    CheckControl:
    jsr LoadFrameControl
    ldy #FRAME_CONTROL_KIND
    lda [Bar],y
    cmp WantedKind
    beq Found
    ldy #2
    lda [Bar],y
    tax
    lda [Bar]

    ;; A and X have the handle of the next one.
    HasNext:
    sta HandleLow
    stx HandleHigh
    ora HandleHigh
    bne CheckControl
    sec
    rts

    ;; It is.
    Found:
    lda HandleLow
    ldx HandleHigh
    clc
    rts
.endproc

;; Loads the pointer to the record of the control.
.proc LoadFrameControl
    ;; The control's handle.
    ControlHandle = $19

    ;; The pointer to its record: its low word.
    PointerLow = $1D

    ;; Its high word.
    PointerHigh = $1F

    ldy #2
    lda [ControlHandle],y
    sta PointerHigh
    lda [ControlHandle]
    sta PointerLow
    rts
.endproc

;; <FRAME_CALL_SET_DATA_SIZE>: stores the size of the data, and has the scroll bars show it. It is at least what is
;; before the content's end now. Without a scroll bar for it, the height or the width isn't stored.
;; In: A = the height, X = the width
.proc SetDataSizes
    ;; The control's handle: its low word.
    HandleLow = $19

    ;; Its high word.
    HandleHigh = $1B

    ;; The pointer to its record.
    Bar = $1D

    and #DATA_SIZE_MASK
    sta WindowDefinition::FirstLow
    txa
    and #DATA_SIZE_MASK
    sta WindowDefinition::FirstHigh
    jsr StartFrame
    lda #FRAME_KIND_RIGHT_BAR
    jsr FindFrameControl
    bcs SetWidth
    ldy #CONTROL_VALUE
    lda [Bar],y
    ldy #FRAME_CONTROL_VIEW
    clc
    adc [Bar],y
    cmp WindowDefinition::FirstLow
    bcc HasHeight
    sta WindowDefinition::FirstLow

    ;; FirstLow has the height.
    HasHeight:
    ldy #WINDOW_DATA_HEIGHT
    lda WindowDefinition::FirstLow
    cmp [WindowDefinition::ItsWindow],y
    beq SetWidth
    sta [WindowDefinition::ItsWindow],y
    pha
    pea $FFFF
    pei (HandleHigh)
    pei (HandleLow)
    ldx #TOOL_SET_CTL_PARAMS
    jsl ToolDispatcher

    ;; The bar at the bottom shows the width.
    SetWidth:
    lda #FRAME_KIND_BOTTOM_BAR
    jsr FindFrameControl
    bcs Finish
    ldy #CONTROL_VALUE
    lda [Bar],y
    ldy #FRAME_CONTROL_VIEW
    clc
    adc [Bar],y
    cmp WindowDefinition::FirstHigh
    bcc HasWidth
    sta WindowDefinition::FirstHigh

    ;; FirstHigh has the width.
    HasWidth:
    ldy #WINDOW_DATA_WIDTH
    lda WindowDefinition::FirstHigh
    cmp [WindowDefinition::ItsWindow],y
    beq Finish
    sta [WindowDefinition::ItsWindow],y
    pha
    pea $FFFF
    pei (HandleHigh)
    pei (HandleLow)
    ldx #TOOL_SET_CTL_PARAMS
    jsl ToolDispatcher

    ;; Ends the drawing in the frame.
    Finish:
    jsr EndFrameCall
    clc
    rts
.endproc

;; Moves the content to another origin, and has the program's routine draw what comes in, with that as the port's
;; visible region. Without such a routine, it is drawn at the next update.
;;
;; The region isn't freed after the program's routine has drawn it, a bug of Apple's.
;; In: A = the line, X = the column
.proc ScrollContent
    ;; The handle of the region that comes in: its low word.
    RegionLow = $19

    ;; Its high word.
    RegionHigh = $1B

    ;; How many lines the content moves.
    LineChange = $1D

    ;; How many columns.
    ColumnChange = $1F

    sta WindowDefinition::FirstLow
    txa
    ldy #WINDOW_ORIGIN_MASK
    and [WindowDefinition::ItsWindow],y
    sta WindowDefinition::FirstHigh
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc WindowDefinition::FirstHigh
    sta ColumnChange
    lda WindowDefinition::FirstHigh
    sta [WindowDefinition::ItsWindow],y
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc WindowDefinition::FirstLow
    sta LineChange
    lda WindowDefinition::FirstLow
    sta [WindowDefinition::ItsWindow],y
    ldy #WINDOW_UPDATE + 2
    jsr PushRecordLong
    pei (ColumnChange)
    pei (LineChange)
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta RegionLow
    pla
    sta RegionHigh
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    jsr StartContent
    ldx WindowDefinition::ItsWindow + 2
    lda WindowDefinition::ItsWindow
    clc
    adc #WINDOW_BOX_TOP
    bcc HasBox
    inx

    ;; The pointer to the port's rectangle is right.
    HasBox:
    phx
    pha
    pei (ColumnChange)
    pei (LineChange)
    pei (RegionHigh)
    pei (RegionLow)
    ldx #TOOL_SCROLL_RECT
    jsl ToolDispatcher
    ldy #WINDOW_CONTENT_DRAW + 1
    lda [WindowDefinition::ItsWindow],y
    bne DrawIt
    pei (RegionHigh)
    pei (RegionLow)

    ; The region is in the port's coordinates, and that of the window's update in those of the screen.
    ldy #WINDOW_BOUNDS_LEFT
    lda [WindowDefinition::ItsWindow],y
    eor #$FFFF
    inc a
    pha
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    eor #$FFFF
    inc a
    pha
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    pei (RegionHigh)
    pei (RegionLow)
    ldy #WINDOW_UPDATE + 2
    jsr PushRecordLong
    ldy #WINDOW_UPDATE + 2
    jsr PushRecordLong
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher
    pei (RegionHigh)
    pei (RegionLow)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    bra Finish

    ;; There is a routine.
    DrawIt:
    ldy #WINDOW_VISIBLE + 2
    lda [WindowDefinition::ItsWindow],y
    pha
    lda RegionHigh
    sta [WindowDefinition::ItsWindow],y
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    pha
    lda RegionLow
    sta [WindowDefinition::ItsWindow],y
    ldy #WINDOW_CONTENT_DRAW + 1
    lda [WindowDefinition::ItsWindow],y
    tax
    dey

    ; The routine gets the program's direct page and data bank.
    lda [WindowDefinition::ItsWindow],y
    phd
    phb
    pha
    ldy #GLOBALS_PROGRAM_BANK
    lda [WindowDefinition::Globals],y
    pha
    plb
    plb
    ldy #GLOBALS_PROGRAM_PAGE
    lda [WindowDefinition::Globals],y
    tcd
    pla
    jsl FIRMWARE_BANK + CallRoutine
    plb
    pld
    ldy #WINDOW_VISIBLE
    pla
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    pla
    sta [WindowDefinition::ItsWindow],y

    ;; Puts the origin and the port back.
    Finish:
    jsr ResetOrigin
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    rts
.endproc

;; <FRAME_CALL_GET_ORIGIN_MASK>.
;; Out: A = the bits, X = 0
.proc GiveOriginMask
    ldy #WINDOW_ORIGIN_MASK
    lda [WindowDefinition::ItsWindow],y
    ldx #0
    clc
    rts
.endproc

;; <FRAME_CALL_GET_GROW_LIMITS>.
;; Out: A = the height, X = the width
.proc GiveGrowLimits
    ldy #WINDOW_GROW_WIDTH
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_SCROLL>.
;; Out: A = the lines, X = the columns
.proc GiveScroll
    ldy #WINDOW_SCROLL_COLUMNS
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_PAGE>.
;; Out: A = the lines, X = the columns
.proc GivePage
    ldy #WINDOW_PAGE_COLUMNS
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_INFO_REFERENCE>.
;; Out: A = the low word, X = the high word
.proc GiveInfoReference
    ldy #WINDOW_INFO_REFERENCE + 2
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_INFO_DRAW>.
;; Out: A = the low word of the routine's address, X = its high word
.proc GiveInfoDraw
    ldy #WINDOW_INFO_DRAW + 2
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_ORIGIN>.
;; Out: A = the line, X = the column
.proc GiveOrigin
    ldy #WINDOW_ORIGIN_COLUMN
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_TITLE>.
;; Out: A = the low word of the pointer or the handle, X = its high word
.proc GiveTitle
    ldy #WINDOW_TITLE + 2
    bra GiveDataSize::LoadLong
.endproc

;; <FRAME_CALL_GET_COLORS>: gives the table for windows without one, if the window has none.
;; Out: A = the low word of the pointer or the handle, X = its high word
.proc GiveColors
    ldy #WINDOW_COLORS + 2
    lda [WindowDefinition::ItsWindow],y
    tax
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    bne Exit
    txy
    bne Exit
    ldy #GLOBALS_COLORS + 2
    lda [WindowDefinition::Globals],y
    tax
    dey
    dey
    lda [WindowDefinition::Globals],y

    ;; Returns.
    Exit:
    clc
    rts
.endproc

;; <FRAME_CALL_GET_DATA_SIZE>.
;; Out: A = the height, X = the width
.proc GiveDataSize
    ldy #WINDOW_DATA_WIDTH

    ;; Loads the long word whose high word is at the place Y of the window's record.
    LoadLong:
    lda [WindowDefinition::ItsWindow],y
    tax
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    clc
    rts
.endproc

;; <FRAME_CALL_SET_ZOOM>: copies the rectangle. The window isn't zoomed any more.
;; In: A = the low word of the pointer to the rectangle, X = its high word
.proc StoreZoom
    ;; The pointer to the rectangle.
    NewZoom = $15

    ;; The pointer to the place for it.
    ZoomPlace = $19

    sta NewZoom
    stx NewZoom + 2
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #$FFFF - FRAME_ZOOMED
    sta [WindowDefinition::ItsWindow],y
    jsr GiveZoom
    sta ZoomPlace
    stx ZoomPlace + 2
    ldy #6

    ;; The next byte, from the end, with the one after it.
    CopyByte:
    lda [NewZoom],y
    sta [ZoomPlace],y
    dey
    bpl CopyByte
    brl FindWindowRegions::FindLimits
.endproc

;; <FRAME_CALL_SET_TITLE>: frees the title before if it has a handle, stores the new one, and draws the title bar and
;; the information bar.
;; In: A = the low word of the pointer or the handle, X = its high word
.proc StoreTitle
    phx
    pha
    ldy #WINDOW_TITLE + 2
    lda [WindowDefinition::ItsWindow],y
    bpl HasRoom
    and #$FFFF - HANDLE_FLAG
    pha
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Stores the title.
    HasRoom:
    pla
    plx
    ldy #WINDOW_TITLE
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    txa
    sta [WindowDefinition::ItsWindow],y
    jsr StartFrame
    jsr MeasureTitle
    lda #FRAME_KIND_TITLE
    jsr FindFrameControl
    bcs Finish
    phx
    pha
    pha
    phx

    ; A new value has the title bar find the title's place.
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_VISIBLE
    bne DrawBars
    pla
    pla
    bra Finish

    ;; The window is visible.
    DrawBars:
    ldx #TOOL_DRAW_ONE_CTL
    jsl ToolDispatcher
    lda #FRAME_KIND_INFO
    jsr FindFrameControl
    bcs Finish
    phx
    pha
    ldx #TOOL_DRAW_ONE_CTL
    jsl ToolDispatcher

    ;; Ends the drawing in the frame.
    Finish:
    brl EndFrameCall
.endproc

;; <FRAME_CALL_SET_COLORS>: frees the table before if it has a handle, and stores the new one. 0 is for the usual
;; colors.
;; In: A = the low word of the pointer or the handle, X = its high word
.proc StoreColors
    tay
    bne HasTable
    txy
    bne HasTable
    lda #UsualColors & $FFFF
    ldx #FIRMWARE_BANK >> 16

    ;; A and X have the table.
    HasTable:
    phx
    pha
    ldy #WINDOW_COLORS + 2
    lda [WindowDefinition::ItsWindow],y
    bpl HasRoom
    and #$FFFF - HANDLE_FLAG
    pha
    dey
    dey
    lda [WindowDefinition::ItsWindow],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Stores it.
    HasRoom:
    pla
    plx
    ldy #WINDOW_COLORS
    sta [WindowDefinition::ItsWindow],y
    iny
    iny
    txa
    sta [WindowDefinition::ItsWindow],y
    rts
.endproc

;; The usual colors, as <StandardColors> has them.
UsualColors:
    .word $0000, $0F0F, $0000, $F0F0, $00F0

;; <FRAME_CALL_SET_FRAME>.
;; In: A = the bits
.proc StoreFrame
    ldy #WINDOW_FRAME
    sta [WindowDefinition::ItsWindow],y
    rts
.endproc

;; <FRAME_CALL_GET_ZOOM>.
;; Out: A = the low word of the pointer to the rectangle, X = its high word
.proc GiveZoom
    ;; The pointer to the window's record: its low word.
    RecordLow = $44

    ;; Its high word.
    RecordHigh = $46

    ldx RecordHigh
    lda RecordLow
    clc
    adc #WINDOW_ZOOM
    bcc Exit
    inx

    ;; Returns.
    Exit:
    rts
.endproc

;; <FRAME_CALL_GET_FRAME>.
;; Out: A = the bits
.proc GiveFrame
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    rts
.endproc

;; <FRAME_CALL_GET_INFO_BOX>: stores the rectangle of the information bar without its frame, or an empty one.
;; In: A = the low word of the pointer to the place for it, X = its high word
;; Out: carry = set without an information bar
.proc GiveInfoBox
    ;; The pointer to the place.
    BoxPlace = $15

    ;; The control's handle.
    InfoHandle = $19

    ;; The pointer to its rectangle.
    InfoBox = $1D

    sta BoxPlace
    stx BoxPlace + 2
    lda #FRAME_KIND_INFO
    jsr FindFrameControl
    bcs Empty
    sta InfoHandle
    stx InfoHandle + 2
    ldy #2
    lda [InfoHandle],y
    tay
    lda [InfoHandle]
    clc
    adc #CONTROL_RECTANGLE
    bcc HasPointer
    iny

    ;; The pointer to the rectangle is right.
    HasPointer:
    sta InfoBox
    sty InfoBox + 2
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    lda [InfoBox],y
    sta [BoxPlace],y
    dey
    dey
    bpl CopyWord
    pei (BoxPlace + 2)
    pei (BoxPlace)
    jsr PushPenSize
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    clc
    rts

    ;; Stores an empty rectangle.
    Empty:
    ldy #6
    lda #0

    ;; The next word, from the end.
    ClearWord:
    sta [BoxPlace],y
    dey
    dey
    bpl ClearWord
    sec
    rts
.endproc

;; <FRAME_CALL_START_INFO>: has drawing go to the information bar, and stores its rectangle, which is empty if the
;; window isn't visible.
;; In: A = the low word of the pointer to the place for the rectangle, X = its high word
.proc StartInfo
    ;; The pointer to the record of a window in front of this one.
    Before = $19

    ;; Its high word.
    BeforeHigh = $1B

    jsr GiveInfoBox
    bcs StartVisible
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_VISIBLE
    bne StartVisible
    brl GiveInfoBox::Empty

    ;; Takes what the windows in front of this one cover out of the clipping region of the Window Manager's port.
    StartVisible:
    pha
    pha
    ldx #TOOL_GET_W_MGR_PORT
    jsl ToolDispatcher
    pla
    sta Before
    pla
    sta BeforeHigh
    ldy #(GLOBALS_CLIP - GLOBALS_PORT)
    lda [Before],y
    sta WindowDefinition::FirstLow
    iny
    iny
    lda [Before],y
    sta WindowDefinition::FirstHigh
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    sec
    sbc #WINDOW_POINTER_PORT
    bcs CheckWindow
    dex
    bra CheckWindow

    ;; Takes one of them out.
    TakeOut:
    pei (WindowDefinition::FirstHigh)
    pei (WindowDefinition::FirstLow)
    ldy #WINDOW_STRUCTURE + 2
    lda [Before],y
    pha
    dey
    dey
    lda [Before],y
    pha
    pei (WindowDefinition::FirstHigh)
    pei (WindowDefinition::FirstLow)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    ldy #WINDOW_NEXT + 2
    lda [Before],y
    tax
    lda [Before]

    ;; Is it this window?
    CheckWindow:
    sta Before
    stx BeforeHigh
    cmp WindowDefinition::ItsWindow
    bne TakeOut
    cpx WindowDefinition::ItsWindow + 2
    bne TakeOut
    brl StartFrame
.endproc

;; <FRAME_CALL_DRAW_INFO>: draws the information bar of a window that is visible.
.proc DrawInfo
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_VISIBLE
    bne Draw
    rts

    ;; It is visible.
    Draw:
    jsr StartInfo::StartVisible
    lda #FRAME_KIND_INFO
    jsr FindFrameControl
    bcs EndInfo
    phx
    pha
    ldx #TOOL_DRAW_ONE_CTL
    jsl ToolDispatcher

    ;; <FRAME_CALL_END_INFO> comes here: has the clipping region be all of the screen again.
    EndInfo:
    pea FIRMWARE_BANK >> 16
    pea WholeScreen & $FFFF
    ldx #TOOL_CLIP_RECT
    jsl ToolDispatcher
    brl EndFrameCall
.endproc

;; The rectangle of a screen of 640 columns.
WholeScreen:
    .word 0, 0, 200, 640

;; <FRAME_CALL_ZOOM>: gives the window its other size, and the origin that it had with that.
.proc ZoomFrame
    ;; The pointer to the window's record: its low word.
    RecordLow = $44

    ;; Its high word.
    RecordHigh = $46

    ldy #210
    lda [RecordLow],y
    eor #FRAME_ZOOMED
    sta [RecordLow],y
    and #FRAME_ZOOMED
    bne GetsZoomed
    jsr ExchangeOrigin
    bra Exchange

    ;; It gets zoomed: the origin stays, and is kept.
    GetsZoomed:
    jsr KeepZoomOrigin

    ;; Exchanges the two rectangles, and changes the size.
    Exchange:
    jsr ExchangeZoom
    lda WindowDefinition::PartRight
    sec
    sbc WindowDefinition::PartLeft
    tax
    lda WindowDefinition::PartBottom
    sec
    sbc WindowDefinition::PartTop
    jsr WindowResizes::FitOrigin
    pea 0
    jsr PushPart
    ldx RecordHigh
    lda RecordLow
    clc
    adc #WINDOW_PORT
    bcc HasPointer
    inx

    ;; The pointer to the port is right.
    HasPointer:
    phx
    pha
    ldx #TOOL_RESIZE_WINDOW
    jsl ToolDispatcher
    clc
    rts
.endproc

;; Keeps the content's origin for when the window is not zoomed any more.
.proc KeepZoomOrigin
    ldy #WINDOW_ORIGIN_LINE
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_ZOOMED_ORIGIN
    sta [WindowDefinition::ItsWindow],y
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    ldy #WINDOW_ZOOMED_ORIGIN + 2
    sta [WindowDefinition::ItsWindow],y
    rts
.endproc

;; Loads the rectangle for the zoom box to PartTop, and stores the one of the content now in its place.
.proc ExchangeZoom
    ldy #WINDOW_CONTENT
    jsr LoadHandleBox
    ldy #WINDOW_ZOOM + 6
    ldx #6

    ;; The next word, from the end.
    NextWord:
    lda [WindowDefinition::ItsWindow],y
    sta WindowDefinition::PartTop,x
    lda WindowDefinition::WholeTop,x
    sta [WindowDefinition::ItsWindow],y
    dey
    dey
    dex
    dex
    bpl NextWord
    rts
.endproc

;; <FRAME_CALL_START_DRAWING>: has the window's port be the port, with the content's origin.
.proc StartContent
    ;; The pointer to the window's record: its low word.
    RecordLow = $44

    ;; Its high word.
    RecordHigh = $46

    ldx RecordHigh
    lda RecordLow
    clc
    adc #WINDOW_PORT
    bcc HasPointer
    inx

    ;; The pointer to the port is right.
    HasPointer:
    phx
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    ldy #234
    lda [RecordLow],y
    tax
    dey
    dey
    lda [RecordLow],y
    jsr ResetOrigin::SetTo
    clc
    rts
.endproc

;; <FRAME_CALL_MOVING>: a window that moves isn't zoomed any more. Gives its long word back.
.proc WindowMoves
    pha
    phx
    jsr ForgetZoom
    plx
    pla
    rts
.endproc

;; <FRAME_CALL_GROWING>: a window whose size the user drags isn't zoomed any more, and the zoom box gives it the size
;; from before.
.proc ForgetZoom
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_ZOOMED
    beq Exit
    lda [WindowDefinition::ItsWindow],y
    eor #FRAME_ZOOMED
    sta [WindowDefinition::ItsWindow],y
    jsr ExchangeZoom
    jsr KeepZoomOrigin

    ;; Returns.
    Exit:
    rts
.endproc

;; Exchanges the content's origin and the one that was kept for the zoom box.
.proc ExchangeOrigin
    ldy #WINDOW_ORIGIN_LINE
    ldx #WINDOW_ZOOMED_ORIGIN
    jsr ExchangeWord
    iny
    iny
    inx
    inx

    ;; Exchanges the word at Y and the one at X.
    ExchangeWord:
    phx
    phy
    lda [WindowDefinition::ItsWindow],y
    pha
    txy
    lda [WindowDefinition::ItsWindow],y
    tax
    pla
    sta [WindowDefinition::ItsWindow],y
    ply
    txa
    sta [WindowDefinition::ItsWindow],y
    plx
    rts
.endproc

;; <FRAME_CALL_RESIZING>: limits the new size, and has the origin or the size of the data fit it.
;; In: A = the low word of the pointer to the new height and width, X = its high word
;; Out: A = 1 if the origin is right for the size, and 0 if it was stored again
.proc WindowResizes
    ;; The pointer to the two words.
    SizePlace = $15

    ;; The result.
    SameOrigin = $19

    sta SizePlace
    stx SizePlace + 2
    ldy #2
    lda [SizePlace],y
    tax
    lda [SizePlace]
    ldy #WINDOW_GROW_HEIGHT
    cmp [WindowDefinition::ItsWindow],y
    bcc HasHeight
    lda [WindowDefinition::ItsWindow],y

    ;; A has the height.
    HasHeight:
    pha
    ldy #WINDOW_GROW_WIDTH
    txa
    cmp [WindowDefinition::ItsWindow],y
    bcc HasWidth
    lda [WindowDefinition::ItsWindow],y

    ;; A has the width.
    HasWidth:
    ldy #2
    sta [SizePlace],y
    tax
    pla
    sta [SizePlace]

    ;; A has the height and X the width. FirstLow and FirstHigh keep them.
    FitOrigin:
    sta WindowDefinition::FirstLow
    stx WindowDefinition::FirstHigh
    stz SameOrigin
    inc SameOrigin
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_FLEXIBLE
    beq LimitOrigin
    ldy #WINDOW_ORIGIN_LINE
    lda [WindowDefinition::ItsWindow],y
    clc
    adc WindowDefinition::FirstLow
    ldy #WINDOW_DATA_HEIGHT
    cmp [WindowDefinition::ItsWindow],y
    bcc FitWidth
    sta [WindowDefinition::ItsWindow],y

    ;; The size of the data gets larger, if the window has <FRAME_FLEXIBLE>.
    FitWidth:
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    clc
    adc WindowDefinition::FirstHigh
    ldy #WINDOW_ORIGIN_MASK
    and [WindowDefinition::ItsWindow],y
    ldy #WINDOW_DATA_WIDTH
    cmp [WindowDefinition::ItsWindow],y
    bcc Exit
    sta [WindowDefinition::ItsWindow],y
    bra Exit

    ;; The content isn't to show more than there is data.
    LimitOrigin:
    ldy #WINDOW_ORIGIN_LINE
    lda [WindowDefinition::ItsWindow],y
    clc
    adc WindowDefinition::FirstLow
    ldy #WINDOW_DATA_HEIGHT
    cmp [WindowDefinition::ItsWindow],y
    bcc LimitColumn
    beq LimitColumn
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc WindowDefinition::FirstLow
    bcs StoreLine
    lda #0

    ;; Stores the line.
    StoreLine:
    ldy #WINDOW_ORIGIN_LINE
    sta [WindowDefinition::ItsWindow],y
    stz SameOrigin

    ;; The column the same way.
    LimitColumn:
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    clc
    adc WindowDefinition::FirstHigh
    ldy #WINDOW_ORIGIN_MASK
    and [WindowDefinition::ItsWindow],y
    ldy #WINDOW_DATA_WIDTH
    cmp [WindowDefinition::ItsWindow],y
    bcc Exit
    beq Exit
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc WindowDefinition::FirstHigh
    bcs StoreColumn
    lda #0

    ;; Stores the column.
    StoreColumn:
    ldy #WINDOW_ORIGIN_MASK
    and [WindowDefinition::ItsWindow],y
    ldy #WINDOW_ORIGIN_COLUMN
    sta [WindowDefinition::ItsWindow],y
    stz SameOrigin

    ;; Returns.
    Exit:
    lda SameOrigin
    clc
    rts
.endproc
