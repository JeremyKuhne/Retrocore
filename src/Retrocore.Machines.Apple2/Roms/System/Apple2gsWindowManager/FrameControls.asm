; retrocore: style=strict
;; The definition procedures of the title bar and the information bar, which are controls of a window's frame, and the
;; patterns for filling.

;; Handles a message to a title bar, as the definition procedure of a control: the caller pushes room for a long
;; result, the message, a long word and the control's handle, and the routine takes the last three away.
;; Out: carry = clear
.proc TitleBarDefinition
    ;; The pointer to the window's record.
    WindowOfBar = $01

    ;; The pointer to the tool set's own block.
    Globals = $05

    ;; The pointer to the window's color table.
    Colors = $09

    ;; A rectangle: its top.
    PartTop = $0F

    ;; Its left side.
    PartLeft = $11

    ;; Its bottom.
    PartBottom = $13

    ;; Its right side.
    PartRight = $15

    ;; The pointer to the control's record.
    Bar = $17

    ;; The caller's direct page.
    CallerPage = $26

    ;; The return address.
    ReturnTo = $28

    ;; The control's handle.
    BarHandle = $2B

    ;; The long word.
    Argument = $2F

    ;; The message.
    MessageNumber = $33

    ;; The result.
    Answer = $35

    jsr BeginBar
    stz Answer
    stz Answer + 2
    lda MessageNumber
    cmp #FRAME_MESSAGES
    bcs EndMessage
    asl a
    tax
    jsr (TitleBarMessages,x)

    ;; Moves the return address over the parameters.
    EndMessage:
    lda ReturnTo + 1
    sta MessageNumber
    lda ReturnTo
    sta Argument + 3
    ldx CallerPage
    tsc
    clc
    adc #$31
    tcs
    txa
    tcd
    rtl
.endproc

;; The routines of a title bar's messages, from <MESSAGE_DRAW> on.
TitleBarMessages:
    .word DrawTitleBar
    .word DrawTitleBar::IgnoreBarMessage
    .word HitTitleBar
    .word PlaceTitle
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word PlaceTitle
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word BarRecordSize

;; The message that draws the title bar, or one of its boxes.
.proc DrawTitleBar
    ;; The control's flags.
    BoxFlags = $1B

    ;; Not 0 for the active window.
    IsActive = $1F

    ;; The part to draw, or 0 for all.
    PartToDraw = $2F

    ;; The highlighted part, or 0.
    PressedPart = $31

    jsr LoadBar
    jsr LoadBarBox
    jsr LoadBarWindow
    jsr LoadBarColors
    ldy #WINDOW_FRAME
    lda [TitleBarDefinition::WindowOfBar],y
    and #FRAME_HIGHLIGHTED
    sta IsActive
    ldy #CONTROL_FLAGS
    lda [TitleBarDefinition::Bar],y
    sta BoxFlags
    pea FONT_FLAG_TITLE
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    ldy #WINDOW_COLORS_TITLE
    lda [TitleBarDefinition::Colors],y
    xba
    ldx IsActive
    beq HasBackground
    ldy #WINDOW_COLORS_TITLE_BAR
    lda [TitleBarDefinition::Colors],y

    ;; A has the title bar's color.
    HasBackground:
    jsr RepeatTitleColor
    pha
    pha
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    ldy #WINDOW_COLORS_TITLE
    lda [TitleBarDefinition::Colors],y
    ldx IsActive
    bne HasTitleColor
    lsr a
    lsr a
    lsr a
    lsr a

    ;; A has the title's color.
    HasTitleColor:
    jsr RepeatTitleColor
    pha
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    pla
    ldy PartToDraw
    beq DrawBar
    brl DrawBoxes

    ;; Draws all of the bar.
    DrawBar:
    and #$00F0
    pha
    ldy #WINDOW_COLORS_FRAME
    lda [TitleBarDefinition::Colors],y
    and #$00F0
    ply
    jsr DrawFilledBox
    lda IsActive
    beq DrawTitle
    ldy #WINDOW_COLORS_TITLE_BAR
    lda [TitleBarDefinition::Colors],y
    and #FILL_KIND
    beq DrawTitle
    jsr PushPartBox
    jsr LoadLineSize
    asl a
    inx
    pha
    phx
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr PushPartBox
    ldy #WINDOW_COLORS_TITLE_BAR
    lda [TitleBarDefinition::Colors],y
    tay
    jsr LoadPattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    jsr LoadBarBox

    ;; How much room has the title? It ends 8 dots before the zoom box, or before the bar's end.
    DrawTitle:
    jsr LoadBar
    lda BoxFlags
    and #TITLE_ZOOM_BOX
    beq NoZoomBox
    ldx #ICON_ZOOM
    jsr (BoxPlaces,x)
    lda TitleBarDefinition::PartLeft
    pha
    jsr LoadBarBox
    pla
    bra HasEnd

    ;; The window has none.
    NoZoomBox:
    lda TitleBarDefinition::PartRight

    ;; A has the place where the room ends.
    HasEnd:
    sec
    sbc #8
    sta TitleBarDefinition::PartRight
    ldy #CONTROL_VALUE
    lda [TitleBarDefinition::Bar],y
    sta TitleBarDefinition::PartLeft
    lda TitleBarDefinition::PartRight
    sec
    sbc TitleBarDefinition::PartLeft
    ldy #WINDOW_TITLE_WIDTH
    cmp [TitleBarDefinition::WindowOfBar],y
    bcs Fits
    jsr ShortenTitle
    pea 0
    bra DrawIt

    ;; The title has room.
    Fits:
    pea $FFFF

    ;; Draws the title, or the shorter one.
    DrawIt:
    ldy #CONTROL_VALUE
    lda [TitleBarDefinition::Bar],y
    pha
    ldy #GLOBALS_TITLE_BASE
    lda [TitleBarDefinition::Globals],y
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    jsr LoadBar
    pla
    bmi WholeTitle
    lda TitleBarDefinition::Globals
    ldx TitleBarDefinition::Globals + 2
    clc
    adc #GLOBALS_TITLE
    bcc HasShortTitle
    inx

    ;; The pointer to that is right.
    HasShortTitle:
    phx
    pha
    bra DrawString

    ;; All of the title.
    WholeTitle:
    jsr PushTitle

    ;; The pointer is on the stack.
    DrawString:
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    jsr UnlockTitle

    ;; Only the active window has the two boxes.
    DrawBoxes:
    lda IsActive
    beq Finish
    jsr LoadBar
    ldy #CONTROL_HIGHLIGHT
    lda [TitleBarDefinition::Bar],y
    and #$00FF
    sta PressedPart
    lda PartToDraw
    beq CloseBox
    cmp #FRAME_PART_CLOSE
    bne CheckZoomBox

    ;; Draws the close box, if the window has one.
    CloseBox:
    lda BoxFlags
    and #TITLE_CLOSE_BOX
    beq CheckZoomBox
    lda #ICON_CLOSE
    jsr DrawBox
    jsr LoadBar

    ;; Is the zoom box to be drawn?
    CheckZoomBox:
    lda PartToDraw
    beq ZoomBox
    cmp #FRAME_PART_ZOOM
    bne Finish

    ;; Draws it, if the window has one.
    ZoomBox:
    lda BoxFlags
    and #TITLE_ZOOM_BOX
    beq Finish
    lda #ICON_ZOOM
    jsr DrawBox

    ;; Puts the font flags back, and unlocks the color table.
    Finish:
    pea 0
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    jsr UnlockBarColors

    ;; Returns. The messages that the bars don't handle come here.
    IgnoreBarMessage:
    rts
.endproc

;; Makes a title that isn't wider than there is room for, in the tool set's block. It ends with the character for
;; three dots and a space, unless not one character has room.
;; In: A = the room
.proc ShortenTitle
    ;; The place of the next character.
    CharacterPlace = $03

    ;; A width, and before that the two characters at the end.
    CharacterWidth = $05

    ;; The pointer to the new title.
    ShortTitle = $07

    ;; The pointer to the title.
    LongTitle = $0B

    ;; The room that is left.
    WidthLeft = $0F

    pha
    jsr PushTitle
    lda TitleBarDefinition::Globals
    ldx TitleBarDefinition::Globals + 2
    clc
    adc #GLOBALS_TITLE
    bcc HasPlace
    inx

    ;; The pointer to the new title is right.
    HasPlace:
    phx
    pha
    pha
    pha
    phd
    tsc
    tcd
    lda #SHORT_TITLE_END
    sta CharacterWidth
    pea 0
    pea 0
    tdc
    clc
    adc #CharacterWidth
    pha
    pea 2
    ldx #TOOL_TEXT_WIDTH
    jsl ToolDispatcher
    lda WidthLeft
    sec
    sbc 1,s
    sta WidthLeft
    pla
    stz CharacterPlace

    ;; Is there room for the next character?
    NextOne:
    ldy CharacterPlace
    iny
    lda [LongTitle],y
    and #$00FF
    pha
    pha
    pha
    ldx #TOOL_CHAR_WIDTH
    jsl ToolDispatcher
    pla
    sta CharacterWidth
    lda WidthLeft
    sec
    sbc CharacterWidth
    bpl HasRoom
    pla
    bra AddEnd

    ;; There is.
    HasRoom:
    sta WidthLeft
    inc CharacterPlace
    ldy CharacterPlace
    pla
    sta [ShortTitle],y
    bra NextOne

    ;; Puts the two characters at the end, and the length at the start.
    AddEnd:
    lda #SHORT_TITLE_END
    ldy CharacterPlace
    iny
    sta [ShortTitle],y
    iny
    sty CharacterPlace
    lda [LongTitle]
    and #$FF00
    ora CharacterPlace
    sta [ShortTitle]
    pld
    tsc
    clc
    adc #14
    tcs
    rts
.endproc

;; Draws the close box or the zoom box.
;; In: A = <ICON_CLOSE> or <ICON_ZOOM>
.proc DrawBox
    ;; The character to draw.
    BoxCharacter = $21

    tax
    ldy DrawTitleBar::PressedPart
    beq HasCharacter
    lda #ICON_PRESSED

    ;; A has the character.
    HasCharacter:
    sta BoxCharacter
    jsr (BoxPlaces,x)
    pha
    pha
    ldx #TOOL_GET_FONT_ID
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_FONT
    jsl ToolDispatcher
    ldy #GLOBALS_ICONS + 2
    lda [TitleBarDefinition::Globals],y
    pha
    dey
    dey
    lda [TitleBarDefinition::Globals],y
    pha
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    pei (TitleBarDefinition::PartLeft)
    pei (TitleBarDefinition::PartTop)
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (BoxCharacter)
    ldx #TOOL_DRAW_CHAR
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_ID
    jsl ToolDispatcher
    rts
.endproc

;; The message for a new title bar or another title: finds the column of the title, in the middle, but not over the
;; close box.
.proc PlaceTitle
    ;; The least column.
    LeastLeft = $1B

    jsr LoadBar
    jsr LoadBarWindow
    stz TitleBarDefinition::PartRight
    ldy #CONTROL_FLAGS
    lda [TitleBarDefinition::Bar],y
    and #TITLE_CLOSE_BOX
    beq HasLeast
    jsr LoadClosePlace

    ;; PartRight has the end of the close box, or 0.
    HasLeast:
    lda TitleBarDefinition::PartRight
    clc
    adc #8
    sta LeastLeft
    jsr LoadBarBox
    lda TitleBarDefinition::PartRight
    sec
    sbc TitleBarDefinition::PartLeft
    ldy #WINDOW_TITLE_WIDTH
    sbc [TitleBarDefinition::WindowOfBar],y
    bcc AtLeast
    lsr a
    cmp LeastLeft
    bcs Store

    ;; It would be left of the least one, or the title is too wide.
    AtLeast:
    lda LeastLeft

    ;; Stores the column as the control's value.
    Store:
    ldy #CONTROL_VALUE
    sta [TitleBarDefinition::Bar],y
    rts
.endproc

;; The message that asks for the part at a place: the close box, the zoom box or the rest. Only the active window has
;; the two boxes.
.proc HitTitleBar
    jsr LoadBar
    jsr LoadBarWindow
    lda #FRAME_PART_TITLE
    sta TitleBarDefinition::Answer
    ldy #WINDOW_FRAME
    lda [TitleBarDefinition::WindowOfBar],y
    and #FRAME_HIGHLIGHTED
    beq Exit
    ldy #CONTROL_FLAGS
    lda [TitleBarDefinition::Bar],y
    and #TITLE_CLOSE_BOX
    beq CheckZoomBox
    ldx #ICON_CLOSE
    jsr IsInBox
    beq CheckZoomBox
    lda #FRAME_PART_CLOSE
    sta TitleBarDefinition::Answer
    rts

    ;; It isn't in the close box. Is it in the zoom box?
    CheckZoomBox:
    ldy #CONTROL_FLAGS
    lda [TitleBarDefinition::Bar],y
    and #TITLE_ZOOM_BOX
    beq Exit
    ldx #ICON_ZOOM
    jsr IsInBox
    beq Exit
    lda #FRAME_PART_ZOOM
    sta TitleBarDefinition::Answer

    ;; Returns.
    Exit:
    rts

    ;; Is the place in the box X?
    IsInBox:
    jsr (BoxPlaces,x)
    pha
    lda #TitleBarDefinition::Argument
    jsr PushVariable & $FFFF
    jsr PushPartBox
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; The message for the size of the record.
.proc BarRecordSize
    lda #FRAME_CONTROL_SIZE
    sta TitleBarDefinition::Answer
    rts
.endproc

;; Handles a message to an information bar, as <TitleBarDefinition> does.
;; Out: carry = clear
.proc InfoBarDefinition
    jsr BeginBar
    stz TitleBarDefinition::Answer
    stz TitleBarDefinition::Answer + 2
    lda TitleBarDefinition::MessageNumber
    cmp #FRAME_MESSAGES
    bcs Handled
    asl a
    tax
    jsr (InfoBarMessages,x)

    ;; The message is handled, or isn't known.
    Handled:
    brl TitleBarDefinition::EndMessage
.endproc

;; The routines of an information bar's messages, from <MESSAGE_DRAW> on.
InfoBarMessages:
    .word DrawInfoBarControl
    .word DrawTitleBar::IgnoreBarMessage
    .word HitInfoBar
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word DrawTitleBar::IgnoreBarMessage
    .word BarRecordSize

;; The message that draws the information bar: fills it, and has the program's routine draw in it, with the bar as the
;; port's visible region.
.proc DrawInfoBarControl
    ;; A region of only the rectangle: its size.
    RegionSize = $0D

    ;; The pointer to the port that the bar is in.
    WindowsPort = $1B

    ;; The pointer to the region. The address of this is the region's handle.
    RegionPointer = $1F

    jsr LoadBar
    jsr LoadBarBox
    jsr LoadBarWindow
    jsr LoadBarColors
    ldy #WINDOW_COLORS_INFO_BAR
    lda [TitleBarDefinition::Colors],y
    and #$00F0
    pha
    ldy #WINDOW_COLORS_FRAME
    lda [TitleBarDefinition::Colors],y
    and #$00F0
    ply
    jsr DrawFilledBox
    jsr PushPartBox
    jsr PushLineSize
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadBar
    ldy #CONTROL_OWNER
    lda [TitleBarDefinition::Bar],y
    sta WindowsPort
    iny
    iny
    lda [TitleBarDefinition::Bar],y
    sta WindowsPort + 2
    ldy #PORT_VISIBLE + 2
    lda [WindowsPort],y
    pha
    lda #0
    sta [WindowsPort],y
    dey
    dey
    lda [WindowsPort],y
    pha
    tdc
    clc
    adc #RegionPointer
    sta [WindowsPort],y
    lda #10
    sta RegionSize
    tdc
    clc
    adc #RegionSize
    sta RegionPointer
    stz RegionPointer + 2
    jsr PushPartBox
    ldy #WINDOW_INFO_REFERENCE + 2
    lda [TitleBarDefinition::WindowOfBar],y
    pha
    dey
    dey
    lda [TitleBarDefinition::WindowOfBar],y
    pha
    ldx TitleBarDefinition::WindowOfBar + 2
    lda TitleBarDefinition::WindowOfBar
    clc
    adc #WINDOW_POINTER_PORT
    bcc HasPointer
    inx

    ;; The routine gets the pointers to the rectangle and to the window, and the long word for it.
    HasPointer:
    phx
    pha
    ldy #WINDOW_INFO_DRAW + 1
    lda [TitleBarDefinition::WindowOfBar],y
    tax
    dey
    lda [TitleBarDefinition::WindowOfBar],y
    jsl FIRMWARE_BANK + CallRoutine
    ldy #PORT_VISIBLE
    pla
    sta [WindowsPort],y
    iny
    iny
    pla
    sta [WindowsPort],y
    jsr UnlockBarColors
    clc
    rts
.endproc

;; The message that asks for the part at a place: the information bar has only one.
.proc HitInfoBar
    lda #FRAME_PART_INFO
    sta TitleBarDefinition::Answer
    rts
.endproc

;; Makes room for the variables of <TitleBarDefinition>, and loads the pointer to the tool set's block.
.proc BeginBar
    plx
    phd
    tsc
    sec
    sbc #$25
    tcs
    tcd
    phx
    pha
    pha
    ldx #TOOL_GET_WINDOW_MGR_GLOBALS
    jsl ToolDispatcher
    pla
    sta TitleBarDefinition::Globals
    pla
    sta TitleBarDefinition::Globals + 2
    rts
.endproc

;; Loads the pointer to the control's record.
.proc LoadBar
    ldy #2
    lda [TitleBarDefinition::BarHandle],y
    sta TitleBarDefinition::Bar + 2
    lda [TitleBarDefinition::BarHandle]
    sta TitleBarDefinition::Bar
    rts
.endproc

;; Loads the control's rectangle.
.proc LoadBarBox
    ldy #CONTROL_RECTANGLE + 6
    ldx #6

    ;; The next word, from the end.
    NextWord:
    lda [TitleBarDefinition::Bar],y
    sta TitleBarDefinition::PartTop,x
    dey
    dey
    dex
    dex
    bpl NextWord
    rts
.endproc

;; Loads the pointer to the window's color table, or to the one for windows without. A table with a handle gets
;; locked.
.proc LoadBarColors
    ldy #WINDOW_COLORS
    lda [TitleBarDefinition::WindowOfBar],y
    tax
    iny
    iny
    lda [TitleBarDefinition::WindowOfBar],y
    bmi IsHandle
    bne HasColors
    txy
    bne HasColors
    ldy #GLOBALS_COLORS
    lda [TitleBarDefinition::Globals],y
    tax
    iny
    iny
    lda [TitleBarDefinition::Globals],y
    bpl HasColors

    ;; It is a handle: bit 31 is set.
    IsHandle:
    stx TitleBarDefinition::Colors
    sta TitleBarDefinition::Colors + 2
    ldy #HANDLE_ATTRIBUTES
    lda [TitleBarDefinition::Colors],y
    ora #ATTRIBUTE_LOCKED
    sta [TitleBarDefinition::Colors],y
    dey
    dey
    lda [TitleBarDefinition::Colors],y
    pha
    lda [TitleBarDefinition::Colors]
    tax
    pla

    ;; A and X have the pointer.
    HasColors:
    stx TitleBarDefinition::Colors
    sta TitleBarDefinition::Colors + 2
    rts
.endproc

;; Is to unlock the color table again, if it has a handle.
;;
;; The two words of the handle are exchanged, a bug of Apple's: the table stays locked, and bit 15 of a word at another
;; address is cleared.
.proc UnlockBarColors
    ;; The handle of the color table.
    Table = $1B

    ldy #WINDOW_COLORS
    lda [TitleBarDefinition::WindowOfBar],y
    tax
    iny
    iny
    lda [TitleBarDefinition::WindowOfBar],y
    bmi IsHandle
    bne Exit
    txy
    bne Exit
    ldy #GLOBALS_COLORS
    lda [TitleBarDefinition::Globals],y
    tax
    iny
    iny
    lda [TitleBarDefinition::Globals],y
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

;; Draws the rectangle of the bar with a frame in one color, and filled with another or a pattern.
;; In: A = the color of the frame, Y = that of the filling, with its kind in the high byte
.proc DrawFilledBox
    ;; The filling's color.
    Filling = $01

    ;; The color of the frame.
    FrameColor = $03

    ;; The filling's color, below the pointer to the rectangle.
    FillingBelow = $05

    ;; The frame's color below that, and later the filling's below two parameters.
    FrameBelow = $07

    pha
    phy
    tya
    and #FILL_KIND
    bne UsePattern
    jsr PushPartBox
    lda FrameBelow,s
    jsr PushColor
    lda FrameBelow,s
    jsr PushColor
    ldx #TOOL_SPECIAL_RECT
    jsl ToolDispatcher
    bcc End
    pla
    pla
    pla
    pla

    ;; Fills it with a pattern, and draws the frame.
    UsePattern:
    lda FrameColor,s
    tay
    jsr LoadPattern
    phx
    phy
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    jsr PushPartBox
    lda FillingBelow,s
    tay
    jsr LoadPattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    jsr PushPartBox
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ;; Takes the two colors off the stack.
    End:
    ply
    pla
    rts
.endproc

;; Pushes a word with a color in all of its dots, under the return address.
;; In: A = the color, in bits 4 to 7
.proc PushColor
    ;; The dots that are ready.
    Dots = $01

    plx
    and #$00F0
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    ora Dots,s
    sta Dots,s
    xba
    ora Dots,s
    sta Dots,s
    phx
    rts
.endproc

;; Gives the pointer to the pattern for a filling.
;; In: Y = the color, with its kind in the high byte
;; Out: Y = the low word of the pointer, X = its high word
.proc LoadPattern
    ;; The dots of one line.
    EvenLine = $01

    ;; Those of the other.
    OddLine = $03

    ;; The pointer to the tool set's own block.
    Globals = $01

    lda TitleBarDefinition::Globals
    ldx TitleBarDefinition::Globals + 2

    ;; A and X have the pointer to the tool set's block here.
    MakeWindowPattern:
    phd
    phx
    pha
    tsc
    tcd
    tya
    and #FILL_KIND
    bne TwoColors
    tya

    ; A pattern has 32 bytes, and the color is in bits 4 to 7.
    and #$00F0
    asl a
    clc
    adc #WindowPatterns & $FFFF
    tay
    ldx #FIRMWARE_BANK >> 16
    brl Exit

    ;; It is a mix of two colors: makes the pattern.
    TwoColors:
    tya
    lsr a
    lsr a
    lsr a
    lsr a
    jsr RepeatColor
    pha
    tya
    jsr RepeatColor
    pha
    cpy #FILL_LINES
    bcs StorePattern

    ; For a mix, every second dot has the other color, and the dots of the next line are the other way round.
    tay
    and #$F0F0
    sta EvenLine,s
    lda OddLine,s
    and #$0F0F
    ora EvenLine,s
    sta EvenLine,s
    lda OddLine,s
    and #$F0F0
    sta OddLine,s
    tya
    and #$0F0F
    ora OddLine,s
    sta OddLine,s

    ;; Stores the lines, from the last one.
    StorePattern:
    ; The pattern has 16 bytes for a screen of 640 columns, and 32 for one of 320.
    ldx #GLOBALS_PATTERN + 14
    ldy #GLOBALS_SCREEN_640
    lda [Globals],y
    bne HasPatternEnd
    ldx #GLOBALS_PATTERN + 30

    ;; X has the place of the last word.
    HasPatternEnd:
    txy
    tax

    ;; The next line, of one word for 640 columns, or of two for 320.
    NextLine:
    jsr StorePatternWord
    txa
    bne OtherLine
    jsr StorePatternWord

    ;; The line after it, with the other dots.
    OtherLine:
    jsr StorePatternWord::StoreEvenLine
    bcc Done
    txa
    bne NextLine
    jsr StorePatternWord::StoreEvenLine
    bcs NextLine

    ;; The pattern is there.
    Done:
    pla
    pla
    ldx Globals + 2
    lda Globals
    clc
    adc #GLOBALS_PATTERN
    bcc HasPointer
    inx

    ;; A has the low word of the pointer.
    HasPointer:
    tay

    ;; Returns.
    Exit:
    pla
    pla
    pld
    rts
.endproc

;; Stores a word of the pattern's odd lines.
;; In: Y = its place
;; Out: Y = the place before it, carry = clear if that is before the pattern
.proc StorePatternWord
    ;; Those of the other.
    EvenLineBelow = $03

    ;; The dots of the one line, below the return address.
    OddLineBelow = $05

    lda OddLineBelow,s
    bra Store

    ;; One of the even lines.
    StoreEvenLine:
    lda EvenLineBelow,s

    ;; Stores A.
    Store:
    sta [LoadPattern::Globals],y
    dey
    dey
    cpy #GLOBALS_PATTERN
    rts
.endproc

;; Gives a word with a color in all of its dots.
;; In: A = the color, in bits 0 to 3
;; Out: A = the word
.proc RepeatColor
    ;; The dots that are ready.
    Dots = $01

    and #$000F
    pha
    asl a
    asl a
    asl a
    asl a
    ora Dots,s
    sta Dots,s
    xba
    ora Dots,s
    plx
    rts
.endproc

;; Pushes the pointer to the rectangle of <TitleBarDefinition>, under the return address.
.proc PushPartBox
    lda #TitleBarDefinition::PartTop
    brl PushVariable & $FFFF
.endproc

;; Pushes a long word of the control's record, under the return address. Nothing calls this.
;; In: Y = the place of its high word
.proc PushBarLong
    plx
    lda [TitleBarDefinition::Bar],y
    pha
    dey
    dey
    lda [TitleBarDefinition::Bar],y
    pha
    phx
    rts
.endproc

;; Loads the rectangle of the zoom box.
.proc LoadZoomPlace
    ldy #CONTROL_RECTANGLE + 6
    lda [TitleBarDefinition::Bar],y
    sec
    sbc #10
    sta TitleBarDefinition::PartRight
    sec
    ldy #GLOBALS_ICON_WIDTH
    sbc [TitleBarDefinition::Globals],y
    sta TitleBarDefinition::PartLeft
    bra LoadClosePlace::HasSides
.endproc

;; Loads the rectangle of the close box.
.proc LoadClosePlace
    lda #10
    sta TitleBarDefinition::PartLeft
    clc
    ldy #GLOBALS_ICON_WIDTH
    adc [TitleBarDefinition::Globals],y
    sta TitleBarDefinition::PartRight

    ;; Both boxes have the same top and the same height.
    HasSides:
    lda #2
    sta TitleBarDefinition::PartTop
    clc
    ldy #GLOBALS_ICON_HEIGHT
    adc [TitleBarDefinition::Globals],y
    sta TitleBarDefinition::PartBottom
    rts
.endproc

;; The routines that load the rectangles of the boxes, for <ICON_CLOSE> and <ICON_ZOOM>.
BoxPlaces:
    .word LoadClosePlace
    .word LoadZoomPlace

;; Gives a word with a color in all of its dots, as <RepeatColor>.
;; In: A = the color, in bits 0 to 3
;; Out: A = the word
.proc RepeatTitleColor
    ;; The dots that are ready.
    Dots = $01

    and #$000F
    pha
    asl a
    asl a
    asl a
    asl a
    ora Dots,s
    sta Dots,s
    xba
    ora Dots,s
    plx
    rts
.endproc

;; Pushes the width and the height of a line, under the return address.
.proc PushLineSize
    jsr LoadLineSize
    ply
    pha
    phx
    phy
    rts
.endproc

;; Loads the size of a line.
;; Out: A = the width of an upright one, X = the height of the others
.proc LoadLineSize
    ldy #GLOBALS_LINE_WIDTH
    lda [TitleBarDefinition::Globals],y
    ldx #1
    rts
.endproc

;; Loads the pointer to the window's record from the control's.
.proc LoadBarWindow
    ldy #FRAME_CONTROL_WINDOW
    lda [TitleBarDefinition::Bar],y
    sta TitleBarDefinition::WindowOfBar
    iny
    iny
    lda [TitleBarDefinition::Bar],y
    sta TitleBarDefinition::WindowOfBar + 2
    rts
.endproc

;; The patterns of the colors 0 to 14, as QuickDraw II has them for 320 columns: 32 bytes each.
WindowPatterns:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11
    .byte $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11
    .byte $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22
    .byte $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22
    .byte $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33
    .byte $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33
    .byte $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44
    .byte $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44
    .byte $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55
    .byte $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55
    .byte $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66
    .byte $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66
    .byte $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77
    .byte $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77
    .byte $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88
    .byte $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88
    .byte $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99
    .byte $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99
    .byte $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA
    .byte $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA
    .byte $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB
    .byte $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB
    .byte $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC
    .byte $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC
    .byte $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD
    .byte $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD
    .byte $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE
    .byte $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE

;; The one of the color 15, which is white.
WhiteWindowPattern:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; Pushes the pointer to the window's title, under the return address. A title with a handle gets locked.
.proc PushTitle
    ;; Its handle.
    TitleHandle = $1B

    ldy #WINDOW_TITLE + 2
    lda [TitleBarDefinition::WindowOfBar],y
    bmi IsHandle
    plx
    pha
    dey
    dey
    lda [TitleBarDefinition::WindowOfBar],y
    pha
    phx
    rts

    ;; It has one: bit 31 is set.
    IsHandle:
    pei (TitleHandle + 2)
    pei (TitleHandle)
    sta TitleHandle + 2
    dey
    dey
    lda [TitleBarDefinition::WindowOfBar],y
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
.endproc

;; Unlocks the title again, if it has a handle.
.proc UnlockTitle
    ;; Its handle.
    TitleHandle = $1B

    ldy #WINDOW_TITLE + 2
    lda [TitleBarDefinition::WindowOfBar],y
    bpl Exit
    pei (TitleHandle + 2)
    pei (TitleHandle)
    sta TitleHandle + 2
    dey
    dey
    lda [TitleBarDefinition::WindowOfBar],y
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
