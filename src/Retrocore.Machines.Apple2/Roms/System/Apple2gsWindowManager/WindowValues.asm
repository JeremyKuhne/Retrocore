; retrocore: style=strict
;; The calls that set and give what a window's record has. Those for the frame are messages to the window's definition
;; procedure.

;; WindowGlobal: sets bits of the tool set's flags, or keeps only some. The caller's result is the flags after that.
;; Out: A = 0, carry = clear
.proc WindowGlobal
    ;; The bits to set, or with bit 15 those to keep.
    Bits = $09

    ;; The caller's result.
    Result = $0B

    jsl IncrementBusyVector
    phd
    tcd
    ldy #GLOBALS_FLAGS
    lda Bits,s
    bpl SetBits
    and [GlobalPointer],y
    bra Store

    ;; Sets them.
    SetBits:
    ora [GlobalPointer],y

    ;; Stores the flags.
    Store:
    sta [GlobalPointer],y
    sta Result,s
    phb
    brl EndWithWord & $FFFF
.endproc

;; SetSysWindow: has a window be a desk accessory's.
;; Out: A = 0, carry = clear
.proc SetSysWindow
    jsr BeginWindowCall
    ldy #WINDOW_SYSTEM_FLAG
    lda [WindowPointer],y
    ora #WINDOW_SYSTEM
    sta [WindowPointer],y
    phb
    brl EndWithLong & $FFFF
.endproc

;; SetContentDraw: stores the pointer to the routine that draws a window's content.
;; Out: A = 0, carry = clear
.proc SetContentDraw
    ;; The value.
    NewValue = $0D

    ;; Its high word.
    NewHigh = $0F

    jsr BeginWindowCall
    ldy #WINDOW_CONTENT_DRAW

    ;; Stores a long word at the place Y in the window's record. Other calls go on here.
    Store:
    lda NewValue,s
    sta [WindowPointer],y
    iny
    iny
    lda NewHigh,s
    sta [WindowPointer],y
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; SetWRefCon: stores a window's long word for the program.
;; Out: A = 0, carry = clear
.proc SetWRefCon
    jsr BeginWindowCall
    ldy #WINDOW_REFERENCE
    bra SetContentDraw::Store
.endproc

;; SetDefProc: stores the pointer to a window's definition procedure.
;; Out: A = 0, carry = clear
.proc SetDefProc
    jsr BeginWindowCall
    ldy #WINDOW_DEFINITION
    bra SetContentDraw::Store
.endproc

;; GetDefProc: puts the pointer to a window's definition procedure in the caller's result.
;; Out: A = 0, carry = clear
.proc GetDefProc
    jsr BeginWindowCall
    ldy #WINDOW_DEFINITION
    bra GetWRefCon::Load
.endproc

;; GetWControls: puts the handle of a window's first control in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWControls
    jsr BeginWindowCall
    ldy #WINDOW_CONTROLS
    bra GetWRefCon::Load
.endproc

;; GetWRefCon: puts a window's long word for the program in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWRefCon
    ;; The caller's result.
    Result = $0D

    jsr BeginWindowCall
    ldy #WINDOW_REFERENCE

    ;; Gives the long word at the place Y in the window's record. Other calls go on here.
    Load:
    lda [WindowPointer],y
    sta Result,s
    iny
    iny
    lda [WindowPointer],y
    sta Result + 2,s
    phb
    brl EndWithLong & $FFFF
.endproc

;; GetContentDraw: puts the pointer to the routine that draws a window's content in the caller's result.
;; Out: A = 0, carry = clear
.proc GetContentDraw
    jsr BeginWindowCall
    ldy #WINDOW_CONTENT_DRAW
    bra GetWRefCon::Load
.endproc

;; GetWFrame: puts the bits of a window's frame in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWFrame
    ;; The caller's result.
    Result = $0D

    jsr BeginWindowCall
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    sta Result,s
    phb
    brl EndWithLong & $FFFF
.endproc

;; GetStructRgn: puts the handle of the region of all of a window in the caller's result.
;; Out: A = 0, carry = clear
.proc GetStructRgn
    jsr BeginWindowCall
    ldy #WINDOW_STRUCTURE
    bra GetWRefCon::Load
.endproc

;; GetContentRgn: puts the handle of the region of a window's content in the caller's result.
;; Out: A = 0, carry = clear
.proc GetContentRgn
    jsr BeginWindowCall
    ldy #WINDOW_CONTENT
    bra GetWRefCon::Load
.endproc

;; GetUpdateRgn: puts the handle of a window's region to be drawn in the caller's result.
;; Out: A = 0, carry = clear
.proc GetUpdateRgn
    jsr BeginWindowCall
    ldy #WINDOW_UPDATE
    bra GetWRefCon::Load
.endproc

;; GetNextWindow: puts the pointer to the window behind a window in the caller's result, or 0.
;; Out: A = 0, carry = clear
.proc GetNextWindow
    ;; The caller's result.
    Result = $0D

    jsr BeginWindowCall
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    dey
    dey
    lda [WindowPointer],y
    jsr ToWindowPointer
    sta Result,s
    txa
    sta Result + 2,s
    phb
    brl EndWithLong & $FFFF
.endproc

;; GetSysWFlag: puts a word that isn't 0 in the caller's result for a desk accessory's window.
;; Out: A = 0, carry = clear
.proc GetSysWFlag
    ;; The caller's result.
    Result = $0D

    jsr BeginWindowCall
    ldy #WINDOW_SYSTEM_FLAG
    lda [WindowPointer],y
    and #WINDOW_SYSTEM
    sta Result,s
    phb
    brl EndWithLong & $FFFF
.endproc

;; SetOriginMask: stores the bits that a content's origin can have in columns.
;; Out: A = 0, carry = clear
.proc SetOriginMask
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_ORIGIN_MASK
    jsr SendFrameCall
    phb
    brl EndWithThreeWords & $FFFF
.endproc

;; SetMaxGrow: stores the greatest size that the user can give a window.
;; Out: A = 0, carry = clear
.proc SetMaxGrow
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_GROW_LIMITS
    bra SetZoomRect::Call
.endproc

;; SetScroll: stores how far an arrow scrolls a window.
;; Out: A = 0, carry = clear
.proc SetScroll
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_SCROLL
    bra SetZoomRect::Call
.endproc

;; SetPage: stores how far a page scrolls a window.
;; Out: A = 0, carry = clear
.proc SetPage
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_PAGE
    bra SetZoomRect::Call
.endproc

;; SetInfoRefCon: stores the long word for the routine that draws a window's information bar.
;; Out: A = 0, carry = clear
.proc SetInfoRefCon
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_INFO_REFERENCE
    bra SetZoomRect::Call
.endproc

;; SetInfoDraw: stores the pointer to the routine that draws a window's information bar.
;; Out: A = 0, carry = clear
.proc SetInfoDraw
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_INFO_DRAW
    bra SetZoomRect::Call
.endproc

;; SetContentOrigin2: scrolls a window's content to an origin, or only stores it.
;; Out: A = 0, carry = clear
.proc SetContentOrigin2
    ;; The caller's direct page.
    ProgramPage = $01

    jsr BeginWindowCall
    lda ProgramPage,s
    ldy #GLOBALS_PROGRAM_PAGE
    sta [GlobalPointer],y
    phb
    phb
    pla
    ldy #GLOBALS_PROGRAM_BANK
    sta [GlobalPointer],y
    lda #FRAME_CALL_SET_ORIGIN
    jsr SendFrameCall
    phb
    brl EndWithFiveWords & $FFFF
.endproc

;; SetContentOrigin: calls <SetContentOrigin2>, which scrolls.
;; Out: A = 0, carry = clear
.proc SetContentOrigin
    ;; Each word of the parameters, as it is pushed.
    ParameterPart = $11

    jsl IncrementBusyVector
    phd
    pea 1
    lda ParameterPart,s
    pha
    lda ParameterPart,s
    pha
    lda ParameterPart,s
    pha
    lda ParameterPart,s
    pha
    ldx #TOOL_SET_CONTENT_ORIGIN2
    jsl ToolDispatcher
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; SetDataSize: stores the size of a window's data, for the directions that have a scroll bar.
;; Out: A = 0, carry = clear
.proc SetDataSize
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_DATA_SIZE
    bra SetZoomRect::Call
.endproc

;; SetZoomRect: stores the rectangle that a window gets by its zoom box.
;; Out: A = 0, carry = clear
.proc SetZoomRect
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_ZOOM

    ;; Has the window's definition procedure do the call in A. Other calls go on here.
    Call:
    jsr SendFrameCall
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; SetWTitle: stores the pointer to a window's title, and draws the title.
;; Out: A = 0, carry = clear
.proc SetWTitle
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_TITLE
    bra SetZoomRect::Call
.endproc

;; SetFrameColor: stores the pointer to a window's color table. Without a window, it is the one for windows without
;; their own, and 0 then the ROM's.
;; Out: A = 0, carry = clear
.proc SetFrameColor
    ;; The low word of the pointer to the window.
    WindowLow = $09

    ;; The word a byte after it.
    WindowMiddle = $0A

    ;; The low word of the pointer to the color table.
    ColorsLow = $0D

    ;; Its high word.
    ColorsHigh = $0F

    jsr BeginWindowCall
    lda WindowLow,s
    bne ForWindow
    lda WindowMiddle,s
    beq ForAll

    ;; There is a window.
    ForWindow:
    lda #FRAME_CALL_SET_COLORS
    bra SetZoomRect::Call

    ;; There is none.
    ForAll:
    lda ColorsLow,s
    bne Store
    lda ColorsHigh,s
    bne Store
    lda #StandardColors
    sta ColorsLow,s
    lda #FIRMWARE_BANK >> 16
    sta ColorsHigh,s

    ;; The pointer is there.
    Store:
    ldy #GLOBALS_COLORS
    lda ColorsLow,s
    sta [GlobalPointer],y
    iny
    iny
    lda ColorsHigh,s
    sta [GlobalPointer],y
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; SetWFrame: stores the bits of a window's frame.
;; Out: A = 0, carry = clear
.proc SetWFrame
    jsr BeginWindowCall
    lda #FRAME_CALL_SET_FRAME
    jsr SendFrameCall
    phb
    brl EndWithThreeWords & $FFFF
.endproc

;; GetMaxGrow: puts the greatest size that the user can give a window in the caller's result.
;; Out: A = 0, carry = clear
.proc GetMaxGrow
    ;; The caller's result.
    Result = $0D

    ;; Its high word.
    ResultHigh = $0F

    jsr BeginWindowCall
    lda #FRAME_CALL_GET_GROW_LIMITS

    ;; Gives the result of the call in A. Other calls go on here.
    Call:
    jsr SendFrameCall
    sta Result,s
    txa
    sta ResultHigh,s
    phb
    brl EndWithLong & $FFFF
.endproc

;; GetScroll: puts how far an arrow scrolls a window in the caller's result.
;; Out: A = 0, carry = clear
.proc GetScroll
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_SCROLL
    bra GetMaxGrow::Call
.endproc

;; GetPage: puts how far a page scrolls it there.
;; Out: A = 0, carry = clear
.proc GetPage
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_PAGE
    bra GetMaxGrow::Call
.endproc

;; GetInfoRefCon: puts the long word for the routine that draws the information bar there.
;; Out: A = 0, carry = clear
.proc GetInfoRefCon
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_INFO_REFERENCE
    bra GetMaxGrow::Call
.endproc

;; GetInfoDraw: puts the pointer to that routine there.
;; Out: A = 0, carry = clear
.proc GetInfoDraw
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_INFO_DRAW
    bra GetMaxGrow::Call
.endproc

;; GetContentOrigin: puts the content's origin there.
;; Out: A = 0, carry = clear
.proc GetContentOrigin
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_ORIGIN
    bra GetMaxGrow::Call
.endproc

;; GetDataSize: puts the size of the window's data there.
;; Out: A = 0, carry = clear
.proc GetDataSize
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_DATA_SIZE
    bra GetMaxGrow::Call
.endproc

;; GetZoomRect: puts the pointer to the rectangle for the zoom box there.
;; Out: A = 0, carry = clear
.proc GetZoomRect
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_ZOOM
    bra GetMaxGrow::Call
.endproc

;; GetWTitle: puts the pointer to the window's title there, or its handle with bit 31.
;; Out: A = 0, carry = clear
.proc GetWTitle
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_TITLE
    bra GetMaxGrow::Call
.endproc

;; GetFrameColor: copies a window's color table.
;;
;; For a table with a handle, it copies the first 10 bytes of the handle's record instead, a bug of Apple's.
;; Out: A = 0, carry = clear
.proc GetFrameColor
    ;; The pointer to the room for it: its low word.
    PointerLow = $0D

    ;; Its high word.
    PointerHigh = $0F

    ;; The pointer to the color table.
    ColorPointer = $DE

    ;; The pointer to the room for the copy.
    RoomPointer = $E2

    jsr BeginWindowCall
    lda #FRAME_CALL_GET_COLORS
    jsr SendFrameCall
    sta ColorPointer
    stx ColorPointer + 2
    lda PointerLow,s
    sta RoomPointer
    lda PointerHigh,s
    sta RoomPointer + 2
    ldy #8

    ;; The next word, from the end.
    CopyWord:
    lda [ColorPointer],y
    sta [RoomPointer],y
    dey
    dey
    bpl CopyWord
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; GetRectInfo: stores the rectangle of a window's information bar.
;; Out: A = 0, carry = clear
.proc GetRectInfo
    jsr BeginWindowCall
    lda #FRAME_CALL_GET_INFO_BOX
    jsr SendFrameCall
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; DrawInfoBar: draws a window's information bar.
;; Out: A = 0, carry = clear
.proc DrawInfoBar
    jsr BeginWindowCall
    lda #FRAME_CALL_DRAW_INFO
    jsr SendFrameCall
    phb
    brl EndWithLong & $FFFF
.endproc

;; StartInfoDrawing: has a program's drawing go to a window's information bar, and stores the bar's rectangle.
;; Out: A = 0, carry = clear
.proc StartInfoDrawing
    jsr BeginWindowCall
    lda #FRAME_CALL_START_INFO
    brl SetZoomRect::Call
.endproc

;; EndInfoDrawing: has drawing go to the program's port again.
;; Out: A = 0, carry = clear
.proc EndInfoDrawing
    jsl IncrementBusyVector
    phd
    tcd
    lda #FRAME_CALL_END_INFO
    jsr SendFrameCall
    phb
    brl EndWithNone & $FFFF
.endproc

;; Has the window's definition procedure do a call, with the parameters of the program.
;; In: A = the call
;; Out: A = the low word of the result, X = its high word
.proc SendFrameCall
    ;; The parameter before the pointer to the window: its low word. The call's own number is on the stack, with a
    ;; return address.
    FirstWord = $11

    ;; Its high word.
    SecondWord = $13

    ;; The word before that.
    ThirdWord = $15

    pha
    lda ThirdWord,s
    sta Work
    lda SecondWord,s
    tay
    lda FirstWord,s
    tax
    pla
.endproc

;; Has the window's definition procedure do a call with up to three words, by a <WINDOW_MESSAGE_CALL>.
;; In: A = the call, X = the first word, Y = the second, Work = the third
;; Out: A = the low word of the result, X = its high word, carry = set for an error
.proc SendCall
    phy
    ldy #GLOBALS_CALL_CODE
    sta [GlobalPointer],y
    iny
    iny
    lda #0
    sta [GlobalPointer],y
    iny
    iny
    txa
    sta [GlobalPointer],y
    iny
    iny
    pla
    sta [GlobalPointer],y
    iny
    iny
    lda Work
    sta [GlobalPointer],y
    jsr PushCall
    pla
    sta MessageArgument
    pla
    sta MessageArgument + 2
    ldx #WINDOW_MESSAGE_CALL
    brl SendWindowMessage
.endproc
