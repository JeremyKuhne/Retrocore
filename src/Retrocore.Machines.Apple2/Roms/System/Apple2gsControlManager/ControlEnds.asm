; retrocore: style=strict
;; How calls begin and end, how the port is kept, and what else most of them use.

;; Copies the part of the port that drawing changes to the stack.
.proc KeepDrawingState
    plx
    tsc
    sec
    sbc #PORT_KEPT_BYTES
    tcs
    phx
    jsr PrepareCopy
    ldy #PORT_KEPT_BYTES - 2

    ;; The next word, from the end.
    CopyWord:
    lda [PrepareCopy::PortPart],y
    sta [PrepareCopy::StackPart],y
    dey
    dey
    bpl CopyWord
    jsr EndCopy
    rts
.endproc

;; Copies it back.
.proc RestoreDrawingState
    jsr PrepareCopy
    ldy #PORT_KEPT_BYTES - 2

    ;; The next word, from the end.
    CopyWord:
    lda [PrepareCopy::StackPart],y
    sta [PrepareCopy::PortPart],y
    dey
    dey
    bpl CopyWord
    jsr EndCopy
    plx
    tsc
    clc
    adc #PORT_KEPT_BYTES
    tcs
    phx
    rts
.endproc

;; Loads the two pointers for the copy, and keeps the words that were there on the stack.
.proc PrepareCopy
    ;; The pointer to the part of the port.
    PortPart = $2D

    ;; The pointer to its copy on the stack.
    StackPart = $31

    plx
    pei (StackPart + 2)
    pei (StackPart)
    pei (PortPart + 2)
    pei (PortPart)
    phx
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    plx
    clc
    adc #PORT_KEPT
    bcc HasPointer
    inx

    ;; The pointer to the port's part is right.
    HasPointer:
    sta PortPart
    stx PortPart + 2
    tsc
    clc
    adc #13
    sta StackPart
    stz StackPart + 2
    rts
.endproc

;; Loads the words again that <PrepareCopy> kept.
.proc EndCopy
    plx
    pla
    sta PrepareCopy::PortPart
    pla
    sta PrepareCopy::PortPart + 2
    pla
    sta PrepareCopy::StackPart
    pla
    sta PrepareCopy::StackPart + 2
    phx
    rts
.endproc

;; Has text be drawn in a color of the control's color table, with its background.
;; In: A = the place of the color in the table for a part that isn't highlighted
.proc SetTextColors
    ;; The color, in more and more of the word.
    Spread = $01

    ldy #GLOBALS_HIGHLIGHT
    clc
    adc [GlobalPointer],y
    tay
    lda [ColorPointer],y
    pha
    and #$000F
    jsr SpreadColor
    pha
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pla
    and #$00F0
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    ora Spread,s
    sta Spread,s
    xba
    ora Spread,s
    sta Spread,s
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    pea TEXT_MODE_COPY
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    rts
.endproc

;; Has all four digits of a word be the color in the lowest.
;; In: A = the color
;; Out: A = the word
.proc SpreadColor
    ;; The color, in more and more of the word.
    Spread = $01

    and #$000F
    pha
    asl a
    asl a
    asl a
    asl a
    ora Spread,s
    sta Spread,s
    xba
    ora Spread,s
    plx
    rts
.endproc

;; Has a font be the one with the icons, and stores the sizes of its arrows.
;; In: A = the low word of its handle, X = its high word
.proc SetIconFont
    ldy #GLOBALS_ICONS
    sta [GlobalPointer],y
    iny
    iny
    txa
    sta [GlobalPointer],y
    ldx #ICON_UP

    ;; Measures the next arrow.
    NextArrow:
    phx
    jsr MeasureIcon
    plx
    ldy #GLOBALS_ICON_HEIGHT
    lda [GlobalPointer],y
    pha
    lda FIRMWARE_BANK + ArrowPlaces - ICON_UP,x
    tay
    pla
    sta [GlobalPointer],y
    iny
    iny
    phy
    ldy #GLOBALS_ICON_WIDTH
    lda [GlobalPointer],y
    ply
    sta [GlobalPointer],y
    inx
    inx
    cpx #ICON_SIZE_BOX
    bne NextArrow
    rts
.endproc

;; Has the icons and the widths be those for the screen's resolution.
.proc TakeScreen
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    ldy #GLOBALS_SCREEN_640
    and #MASTER_SCB_640
    sta [GlobalPointer],y
    beq Is320
    ldy #2
    lda #WideIcons & $FFFF
    ldx #2 * THUMB_LEAST
    bra Store

    ;; The screen has 320 columns.
    Is320:
    ldy #1
    ldx #THUMB_LEAST
    lda #NarrowIcons & $FFFF

    ;; Stores them.
    Store:
    pha
    tya
    ldy #GLOBALS_PEN_WIDTH
    sta [GlobalPointer],y
    pla
    ldy #GLOBALS_ROM_ICONS
    sta [GlobalPointer],y
    iny
    iny
    lda #FIRMWARE_BANK >> 16
    sta [GlobalPointer],y
    ldy #GLOBALS_LEAST_THUMB_WIDTH
    txa
    sta [GlobalPointer],y
    jsr PushRomIcons
    pla
    plx
    jsr SetIconFont
    rts
.endproc

;; Has the pointer to the tool set's block be its work area pointer.
;; In: A = the low word, Y = the high word
.proc StoreBlockPointer
    pea 0
    pea CONTROL_TOOL_SET
    phy
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    rts
.endproc

;; Makes a fixed block for the program's user ID. Nothing calls this.
;; In: A = the size
.proc NewUserBlock
    pha
    ldy #GLOBALS_USER
    lda [GlobalPointer],y
    tay
    pla
.endproc

;; Makes a fixed block, in one bank.
;; In: A = the size, Y = the user ID
;; Out: A = the low word of the handle, X = its high word, carry = set for an error
.proc NewFixedBlock
    ldx #BLOCK_ATTRIBUTES
    pha
    pha
    pea 0
    pha
    phy
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc

;; Begins a call: keeps the direct page and the port, makes room for the variables, and has the direct page be there.
;; For a tool set that isn't active, the system stops with a message.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
.proc BeginCall
    plx
    phd
    phb
    phy
    pha
    phx
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    ply
    plx
    phy
    pha
    tsc
    sec
    sbc #60
    tcs
    tcd
    phx
    lda GlobalPointer
    ora GlobalPointer + 2
    clc
    bne ReturnFromBegin
    pea ERROR_NOT_STARTED
    pea FIRMWARE_BANK >> 16
    pea NotStartedMessage & $FFFF
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher
.endproc

;; The message for a tool set that isn't active, with its length before it.
NotStartedMessage:
    .byte $28, "Control Manager not initialized, error $"

;; Returns to a call that <BeginCall> has begun.
.proc ReturnFromBegin
    rts
.endproc

;; Ends a call without parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndPlainly
    ldx #0
    bra FinishCall
.endproc

;; Ends a call with 4 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithLong
    ldx #4
    bra FinishCall
.endproc

;; Ends a call with 6 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithThreeWords
    ldx #6
    bra FinishCall
.endproc

;; Ends a call with 8 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithTwoLongs
    ldx #8
    bra FinishCall
.endproc

;; Ends a call with 10 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithFiveWords
    ldx #10
    bra FinishCall
.endproc

;; Ends a call with 12 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithThreeLongs
    ldx #12
    bra FinishCall
.endproc

;; Ends a call with 18 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithNineWords
    ldx #18
    bra FinishCall
.endproc

;; Ends a call with 26 bytes of parameters. Nothing uses this.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithThirteenWords
    ldx #26
    bra FinishCall
.endproc

;; Ends a call with 32 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc EndWithEightLongs
    ldx #32
    bra FinishCall
.endproc

;; Ends a call that used <BeginCall>: puts the port and the direct page back, takes the variables and the parameters
;; away, and returns.
;; In: X = the bytes of the parameters, Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
.proc FinishCall
    ;; The bytes of the parameters.
    Bytes = $01

    ;; The end of the two return addresses.
    ReturnHigh = $07

    ;; Their middle.
    ReturnMiddle = $05

    ;; Their start.
    ReturnLow = $03

    phy
    phx
    pei (KeptPort + 2)
    pei (KeptPort)
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    plx
    ply
    tsc
    clc
    adc #68
    tcs
    plb
    tsc
    tcd
    lda ReturnHigh,s
    sta ReturnHigh,x
    lda ReturnMiddle,s
    sta ReturnMiddle,x
    lda ReturnLow,s
    sta ReturnLow,x
    pld
    tsc
    phx
    clc
    adc Bytes,s
    tcs
    tya
    cmp #1
    rtl
.endproc

;; Multiplies two numbers, and divides by a third.
;; In: X = a number, Y = the number to multiply it by, A = the one to divide by
;; Out: X = the result, rounded
.proc ScaleValue
    ;; The remainder.
    Remainder = $03

    ;; The number to divide by.
    Divisor = $07

    ;; The same, with the product and a word more on the stack.
    DivisorBefore = $0B

    pha
    pha
    pha
    pha
    pha
    pha
    pha
    phx
    phy
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pea 0
    lda DivisorBefore,s
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher
    plx
    lda Divisor,s
    lsr a
    cmp Remainder,s
    bcs Exit
    inx

    ;; It isn't to be rounded up.
    Exit:
    pla
    pla
    pla
    pla
    rts
.endproc

;; Has the pen's pattern be a color of the control's color table. Nothing calls this.
;; In: Y = the place of the color
.proc SetPenColor
    jsr PushColorPattern
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    rts
.endproc

;; Pushes the pointer to the pattern of a color of the control's color table, under the return address.
;; In: Y = the place of the color
.proc PushColorPattern
    lda [ColorPointer],y
    and #$00F0
    tay
    jsr MakePattern
    pla
    phx
    phy
    pha
    rts
.endproc

;; Pushes the pointer to the pattern of the outline that is dragged, under the return address.
.proc PushDragPattern
    ldy #GLOBALS_DRAG_PATTERN + 2
    bra PushGlobalLong
.endproc

;; Pushes the handle of the font of icons, under the return address.
.proc PushIconFont
    ldy #GLOBALS_ICONS + 2
.endproc

;; Pushes a long word of the tool set's block, under the return address.
;; In: Y = the place of its high word
.proc PushGlobalLong
    plx
    lda [GlobalPointer],y
    pha
    dey
    dey
    lda [GlobalPointer],y
    pha
    phx
    rts
.endproc

;; Pushes the pointer to the rectangle around an icon, under the return address.
.proc PushIconBox
    lda #GLOBALS_ICON_TOP
    bra PushGlobalPlace
.endproc

;; Pushes a handle of the ROM's font of icons, under the return address.
.proc PushRomIcons
    lda #GLOBALS_ROM_ICONS
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the room for what <Apple2gsToolbox:GetFontInfo> stores, under the return address.
.proc PushFontInfo
    lda #GLOBALS_FONT_ASCENT
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the event record, under the return address.
.proc PushEvent
    lda #GLOBALS_EVENT
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the mouse's place in it, under the return address.
.proc PushEventPlace
    lda #GLOBALS_EVENT_PLACE
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the rectangle that is dragged, under the return address.
.proc PushDraggedBox
    lda #GLOBALS_DRAGGED
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the rectangle that a thumb can be dragged in, under the return address.
.proc PushLimitBox
    lda #GLOBALS_LIMIT
    bra PushGlobalPlace
.endproc

;; Pushes the pointer to the one that the mouse may leave it into, under the return address.
.proc PushSlopBox
    lda #GLOBALS_SLOP
    bra PushGlobalPlace
.endproc

;; Pushes the pointer that a definition procedure gets for <MESSAGE_THUMB>, under the return address.
.proc PushLimitBlock
    lda #GLOBALS_LIMIT_BLOCK
.endproc

;; Pushes the pointer to a place in the tool set's block, under the return address.
;; In: A = the place
.proc PushGlobalPlace
    plx
    clc
    adc GlobalPointer
    tay
    lda #0
    adc GlobalPointer + 2
    pha
    phy
    phx
    rts
.endproc

;; Pushes the direction to drag a thumb in, under the return address.
.proc PushAxis
    ldy #GLOBALS_AXIS
    bra PushGlobalWord
.endproc

;; Pushes the width of an upright line, under the return address.
.proc PushPenWidth
    ldy #GLOBALS_PEN_WIDTH
.endproc

;; Pushes a word of the tool set's block, under the return address.
;; In: Y = the place
.proc PushGlobalWord
    plx
    lda [GlobalPointer],y
    pha
    phx
    rts
.endproc

;; Pushes the pointer to <MouseLine>, under the return address.
.proc PushMousePlace
    lda #MouseLine
    bra PushPagePlace
.endproc

;; Pushes the pointer to <BoxTop>, under the return address.
.proc PushBox
    lda #BoxTop
.endproc

;; Pushes the pointer to a place in the direct page, under the return address.
;; In: A = the place
.proc PushPagePlace
    ;; The place's address.
    PageAddress = $01

    plx
    pea 0
    pha
    tdc
    clc
    adc PageAddress,s
    sta PageAddress,s
    phx
    rts
.endproc

;; Loads the pointer to the record of the window that the call is for, and its first control.
;; Out: carry = set without a window or a control, Y = 0
.proc LoadWindow
    ldx Subject + 2
    lda Subject
    bne HasWindow
    txy
    bne HasWindow
    ldy #0
    sec
    rts

    ;; There is a window.
    HasWindow:
    jsr SetWindowRecord
.endproc

;; Loads the first control of the window.
;; Out: carry = set without one, Y = 0
.proc LoadFirstControl
    ldy #WINDOW_RECORD_CONTROLS + 2
    lda [WindowRecord],y
    tax
    dey
    dey
    lda [WindowRecord],y
    bra LoadSubject::Load
.endproc

;; Loads the control that the call is for.
;; Out: carry = set without one, Y = 0
.proc LoadSubject
    lda Subject
    ldx Subject + 2

    ;; Loads the control whose handle is in A and X.
    Load:
    sta ControlHandle
    stx ControlHandle + 2
    ldy #0
    sec
    ora ControlHandle + 2
    beq Exit
    jsr LoadControl
    clc

    ;; Returns.
    Exit:
    rts
.endproc

;; Loads the pointer to the record of the control's window.
;; Out: A = its low word, X = its high word
.proc LoadOwner
    jsr LoadControl
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    tax
    dey
    dey
    lda [ControlPointer],y
.endproc

;; Loads the pointer to the record of a window.
;; In: A = the low word of the pointer to the window's port, X = its high word
;; Out: A = the low word of the pointer to the record, X = its high word
.proc SetWindowRecord
    sec
    sbc #WINDOW_PORT
    bcs Store
    dex

    ;; The pointer is right.
    Store:
    sta WindowRecord
    stx WindowRecord + 2
    rts
.endproc

;; Has the port of the control's window be the port, and loads the pointer to the control's record.
.proc SetOwnerPort
    jsr LoadControl
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    pha
    dey
    dey
    lda [ControlPointer],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
.endproc

;; Loads the pointer to the control's record, which may have moved.
;; Out: A = its low word, X = its high word
.proc LoadControl
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    tax
    lda [ControlHandle]
    sta ControlPointer
    rts
.endproc

;; Pushes the pointer to the control's title, under the return address. A title of an extended control can be a handle
;; or a resource.
.proc PushTitle
    ;; The low word of the reference.
    TitleLow = $03

    ;; Its high word.
    TitleHigh = $05

    ;; The handle, then the pointer.
    TitlePointer = $05

    jsr LoadData
    ply
    phx
    pha
    phy
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Exit
    jsr LoadMoreFlags
    and #REFERENCE_KIND_MASK
    beq Exit
    cmp #1
    beq TakeHandle
    pha
    pha
    pea RESOURCE_PASCAL_STRING
    jsr LoadData
    phx
    pha
    jsr LoadResourceHandle
    pla
    plx
    sta TitleLow,s
    txa
    sta TitleHigh,s
    jsr LoadControl

    ;; The handle of the title is on the stack: takes the pointer from it.
    TakeHandle:
    phd
    tsc
    tcd
    ldy #2
    lda [TitlePointer],y
    tax
    lda [TitlePointer]
    sta TitlePointer
    stx TitlePointer + 2
    pld

    ;; Returns.
    Exit:
    rts
.endproc

;; Out: A = the flags that only extended controls have
.proc LoadMoreFlags
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    rts
.endproc

;; Loads the reference to the color table from the template of a button, a check box or a radio button.
;; Out: A = its low word, X = its high word
.proc LoadTemplateColors
    ;; The pointer to the template.
    Template = $29

    ldy #TEMPLATE_PROCEDURE + 3
    lda [Template],y
    and #ROM_KINDS
    beq IsButton
    ldy #BUTTON_TEMPLATE_BOX_COLORS + 2
    bra Load

    ;; It is a button's, whose color table comes right after the title.
    IsButton:
    ldy #BUTTON_TEMPLATE_COLORS_OR_VALUE + 2

    ;; Loads the reference.
    Load:
    lda [Template],y
    tax
    dey
    dey
    lda [Template],y
    rts
.endproc

;; Loads the long word of the control that its kind defines, such as the reference to its title.
;; Out: A = its low word, X = its high word
.proc LoadData
    ldy #CONTROL_DATA + 2
    lda [ControlPointer],y
    tax
    dey
    dey
    lda [ControlPointer],y
    rts
.endproc

;; Finds the pattern for a color, or makes it. The patterns for the colors 0 and 15 are ready.
;; In: Y = the color in bits 4 to 7. With a high byte that isn't 0, the pattern has dots of that color and of the one
;;   in bits 0 to 3.
;; Out: Y = the low word of the pointer to the pattern, X = its high word
.proc MakePattern
    ;; The word that is made.
    Mixed = $01

    ;; The word for the one kind of line.
    EvenWord = $03

    ;; The word for the other.
    OddWord = $05

    ;; The pointer to the pattern.
    PatternPointer = $2D

    tya
    and #$FF00
    bne Make
    tya
    and #$00F0
    beq Black
    cmp #$00F0
    bne Make
    ldy #WhitePattern & $FFFF
    bra Ready

    ;; The color 0.
    Black:
    ldy #BlackPattern & $FFFF

    ;; The pattern is in the ROM.
    Ready:
    ldx #FIRMWARE_BANK >> 16
    rts

    ;; Makes it in the tool set's block.
    Make:
    pei (PatternPointer + 2)
    pei (PatternPointer)
    ldx GlobalPointer + 2
    lda GlobalPointer
    clc
    adc #GLOBALS_PATTERN
    bcc HasPointer
    inx

    ;; The pointer is right.
    HasPointer:
    sta PatternPointer
    stx PatternPointer + 2
    tya
    lsr a
    lsr a
    lsr a
    lsr a
    jsr RepeatColor
    sta [PatternPointer]
    cpy #COLOR_DOTTED
    bcs Dotted
    ldy #PATTERN_LAST

    ;; One color: stores the word in all of the pattern.
    StoreWord:
    sta [PatternPointer],y
    dey
    dey
    bne StoreWord
    bra Exit

    ;; Two colors: makes the words for the two kinds of lines.
    Dotted:
    tya
    jsr RepeatColor
    tay
    and #$F0F0
    pha
    lda [PatternPointer]
    and #$0F0F
    ora Mixed,s
    sta Mixed,s
    tya
    and #$0F0F
    pha
    lda [PatternPointer]
    and #$F0F0
    ora Mixed,s
    sta Mixed,s
    ldy #GLOBALS_SCREEN_640 - 1
    lda [GlobalPointer],y
    tax
    bpl Whole
    ldy #14
    bra NextWords

    ;; The pattern has 32 bytes for a screen of 320 columns.
    Whole:
    ldy #PATTERN_LAST

    ;; Stores the words of a line, and then of the next, from the end.
    NextWords:
    jsr StoreOddWord
    txa
    bmi OtherLine
    jsr StoreOddWord

    ;; The other kind of line.
    OtherLine:
    jsr StoreEvenWord
    bmi Drop
    txa
    bmi NextWords
    jsr StoreEvenWord
    bpl NextWords

    ;; Drops the two words.
    Drop:
    pla
    pla

    ;; Loads the pointer for the caller.
    Exit:
    ldy PatternPointer
    ldx PatternPointer + 2
    pla
    sta PatternPointer
    pla
    sta PatternPointer + 2
    rts
.endproc

;; Stores a word of the pattern, and goes on with the one before it.
.proc StoreOddWord
    lda MakePattern::OddWord,s
    bra StoreEvenWord::Store
.endproc

;; Does the same with the other word.
.proc StoreEvenWord
    lda MakePattern::EvenWord,s

    ;; Stores the word in A.
    Store:
    sta [MakePattern::PatternPointer],y
    dey
    dey
    rts
.endproc

;; Does the same as <SpreadColor>.
;; In: A = the color
;; Out: A = the word
.proc RepeatColor
    ;; The color, in more and more of the word.
    Spread = $01

    and #$000F
    pha
    asl a
    asl a
    asl a
    asl a
    ora Spread,s
    sta Spread,s
    xba
    ora Spread,s
    plx
    rts
.endproc

;; Draws the rectangle in <BoxTop> with a frame.
;; In: A = the color of the frame in bits 4 to 7, Y = that of the inside
.proc DrawColoredBox
    ;; The color of the frame.
    FrameColor = $03

    ;; The color of the inside.
    InsideColor = $05

    ;; One of them, with a pointer on the stack too.
    PushedColor = $07

    pha
    phy
    jsr PushBox
    lda PushedColor,s
    jsr PushWordOfColor
    lda PushedColor,s
    jsr PushWordOfColor
    ldx #TOOL_SPECIAL_RECT
    jsl ToolDispatcher

    ; Where SpecialRect isn't there, it draws the two parts itself.
    bcc Exit
    tsc
    clc
    adc #8
    tcs
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    jsr SetPenWidth
    lda FrameColor,s
    beq Fill
    jsr PushWordOfColor
    ldx #TOOL_SET_SOLID_PEN_PAT
    jsl ToolDispatcher

    ;; Fills the rectangle, and draws the frame.
    Fill:
    jsr PushBox
    lda InsideColor,s
    tay
    jsr MakePattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    jsr PushBox
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    ply
    pla
    rts
.endproc

;; Pushes a word with a color in all four digits, under the return address.
;; In: A = the color in bits 4 to 7
.proc PushWordOfColor
    ;; The color, in more and more of the word.
    Spread = $01

    plx
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    ora Spread,s
    sta Spread,s
    xba
    ora Spread,s
    sta Spread,s
    phx
    rts
.endproc

;; Loads the window's next control.
;; Out: zero = set when there is none
.proc LoadNextControl
    lda [ControlPointer]
    tax
    ldy #CONTROL_NEXT + 2
    lda [ControlPointer],y
    bne HasNext
    txy
    beq Exit

    ;; There is one.
    HasNext:
    sta ControlHandle + 2
    stx ControlHandle
    jsr LoadControl
    lda ControlPointer + 1

    ;; Returns.
    Exit:
    rts
.endproc

;; Stores the height and the width of an icon in the tool set's block.
;; In: X = its character
.proc MeasureIcon
    stx Work
.endproc

;; Does so for the character in <Work>.
.proc MeasureWorkIcon
    lda #StoreIconSize
.endproc

;; Calls a routine with the font of icons as the port's, and puts the font, its flags and the style back.
;; In: A = the address of the routine
.proc UseIconFont
    ;; The address of the routine.
    Routine = $0F

    pha
    pha
    ldx #TOOL_GET_TEXT_FACE
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_FONT_FLAGS
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_FONT_ID
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_FONT
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    jsr PushIconFont
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    pea FONT_FLAGS_ICONS
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    pea Restore - 1
    lda Routine,s
    dec a
    pha
    rts

    ;; The routine returns here.
    Restore:
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_ID
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Stores the rectangle around the character in <Work>, with its height and its width in place of the bottom and the
;; right side.
.proc StoreIconSize
    pei (Work)
    jsr PushIconBox
    ldx #TOOL_CHAR_BOUNDS
    jsl ToolDispatcher
    ldy #GLOBALS_ICON_HEIGHT
    lda [GlobalPointer],y
    sec
    ldy #GLOBALS_ICON_TOP
    sbc [GlobalPointer],y
    ldy #GLOBALS_ICON_HEIGHT
    sta [GlobalPointer],y
    ldy #GLOBALS_ICON_WIDTH
    lda [GlobalPointer],y
    sec
    ldy #GLOBALS_ICON_LEFT
    sbc [GlobalPointer],y
    ldy #GLOBALS_ICON_WIDTH
    sta [GlobalPointer],y
    rts
.endproc

;; Loads the control's rectangle.
.proc LoadBox
    ldy #CONTROL_RECTANGLE + 6
.endproc

;; Loads a rectangle of the control's record.
;; In: Y = the place of its last word
.proc LoadBoxFrom
    ldx #6

    ;; The next word, from the end.
    CopyWord:
    lda [ControlPointer],y
    sta BoxTop,x
    dey
    dey
    dex
    dex
    bpl CopyWord
    rts
.endproc
