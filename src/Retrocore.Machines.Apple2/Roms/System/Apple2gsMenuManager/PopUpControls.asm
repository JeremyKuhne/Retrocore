; retrocore: style=strict
;; The controls that are a pop-up menu: a title, and a box with the chosen item.

;; Handles a message to a pop-up menu. The routines of the messages use its variables, which are on the stack.
;;
;; <MESSAGE_RECORD_SIZE> comes before the control has a record.
;; Out: A = 0, carry = clear
.proc PopUpDefinition
    ;; The bytes of the variables.
    FRAME_SIZE = $1E

    ;; The pointer to the menu's record.
    PopUpPointer = $01

    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; A rectangle: its top.
    BoxTop = $09

    ;; Its left side.
    BoxLeft = $0B

    ;; Its bottom.
    BoxBottom = $0D

    ;; Its right side.
    BoxRight = $0F

    ;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
    FontAscent = $11

    ;; The lines below it.
    FontDescent = $13

    ;; The pointer to the color table.
    ColorPointer = $11

    ;; The handle of the block with the item's title while it is locked, or 0.
    TitleHandle = $15

    ;; The pointer to the title of the item.
    ItemString = $19

    ;; Not 0 for a screen of 640 columns, or the ID of the item that was chosen.
    ModeOrItem = $1D

    ;; The caller's return address.
    ReturnAddress = $22

    ;; The control's handle.
    ControlHandle = $25

    ;; The long word that goes with the message, such as the pointer to the template.
    Argument = $29

    ;; The message.
    Message = $2D

    ;; The result.
    Result = $2F

    ;; Where the return address goes: over the parameters.
    ReturnPlace = $2C

    phb
    phd
    phk
    plb
    tsc
    sec
    sbc #FRAME_SIZE
    tcs
    tcd
    lda Message
    cmp #MESSAGE_RECORD_SIZE
    beq CheckMessage
    ldy #HANDLE_ATTRIBUTES
    lda [ControlHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [ControlHandle],y
    lda [ControlHandle]
    sta ControlPointer
    ldy #HANDLE_BLOCK + 2
    lda [ControlHandle],y
    sta ControlPointer + 2

    ;; Is it a message that the table has?
    CheckMessage:
    lda Message
    cmp #MESSAGES_KNOWN
    bcc SendIt
    lda #MESSAGE_THUMB

    ;; Goes to its routine.
    SendIt:
    asl a
    tax
    jsr (PopUpMessages,x)
    sta Result
    stx Result + 2
    lda Message
    cmp #MESSAGE_RECORD_SIZE
    beq Finish
    ldy #HANDLE_ATTRIBUTES
    lda [ControlHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ControlHandle],y

    ;; Moves the return address over the parameters.
    Finish:
    tsc
    clc
    adc #FRAME_SIZE
    tcs
    lda ReturnAddress
    sta ReturnPlace
    lda ReturnAddress + 1
    sta ReturnPlace + 1
    pld
    plb
    pla
    pla
    pla
    pla
    pla
    lda #0
    clc
    rtl
.endproc

;; The routines of the messages.
PopUpMessages:
    .word DrawPopUp
    .word IgnorePopUpMessage
    .word TestPopUp
    .word InitializePopUp
    .word IgnorePopUpMessage
    .word DrawPopUp
    .word IgnorePopUpMessage
    .word DragPopUp
    .word IgnorePopUpMessage
    .word ShowNewValue
    .word IgnorePopUpMessage
    .word MovePopUp
    .word PopUpRecordSize
    .word PressPopUpKey
    .word IgnorePopUpMessage
    .word IgnorePopUpMessage
    .word IgnorePopUpMessage
    .word IgnorePopUpMessage
    .word IgnorePopUpMessage
    .word UpdatePopUp

;; <MESSAGE_RECORD_SIZE>.
;; Out: A = the size, X = 0
.proc PopUpRecordSize
    lda #POP_UP_RECORD_SIZE
    ldx #0
    rts
.endproc

;; Gives 0 for a message that does nothing.
;; Out: A = 0, X = 0
.proc IgnorePopUpMessage
    lda #0
    tax
    rts
.endproc

;; The message for a new control: makes the menu from the template, finds the sizes that are 0, and takes the box out
;; of the control's rectangle.
;;
;; A template that ends with the menu has no value, and one that ends with the value no colors. But one that ends with
;; the menu gets what is behind it for the colors.
;; Out: A = 0, X = 0
.proc InitializePopUp
    pha
    pha
    ldy #POP_UP_TEMPLATE_MORE_FLAGS
    lda [PopUpDefinition::Argument],y
    and #POP_UP_IS_TEXT
    bne IsText
    lda [PopUpDefinition::Argument],y
    and #REFERENCE_KIND_MASK
    pha
    ldy #POP_UP_TEMPLATE_MENU + 2
    lda [PopUpDefinition::Argument],y
    pha
    dey
    dey
    lda [PopUpDefinition::Argument],y
    pha
    ldx #TOOL_NEW_MENU2
    jsl ToolDispatcher
    bra HasMenu

    ;; The menu is a text for <NewMenu>.
    IsText:
    ldy #POP_UP_TEMPLATE_MENU + 2
    lda [PopUpDefinition::Argument],y
    pha
    dey
    dey
    lda [PopUpDefinition::Argument],y
    pha
    ldx #TOOL_NEW_MENU
    jsl ToolDispatcher

    ;; The stack has the menu's handle, which goes to the control.
    HasMenu:
    ldy #POP_UP_MENU
    pla
    sta [PopUpDefinition::ControlPointer],y
    iny
    iny
    pla
    sta [PopUpDefinition::ControlPointer],y
    ldy #POP_UP_NO_MENU
    lda #0
    sta [PopUpDefinition::ControlPointer],y
    iny
    iny
    sta [PopUpDefinition::ControlPointer],y
    ldy #POP_UP_TEMPLATE_FLAGS
    lda [PopUpDefinition::Argument],y
    tax
    and #POP_UP_NO_TITLE
    beq WithTitle
    lda #0
    bra HasWidth

    ;; The title is drawn.
    WithTitle:
    ldy #POP_UP_TEMPLATE_TITLE_WIDTH
    lda [PopUpDefinition::Argument],y
    beq MeasureTitle
    tay
    txa
    and #POP_UP_TITLE_AT_RIGHT
    bne MeasureTitle
    tya
    bra HasWidth

    ;; Finds the title's width.
    MeasureTitle:
    pha
    pha
    pha
    ldy #POP_UP_MENU + 2
    lda [PopUpDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [PopUpDefinition::ControlPointer],y
    pha
    ldx #TOOL_GET_TITLE_OF_MENU
    jsl ToolDispatcher
    lda 1,s
    sta PopUpDefinition::PopUpPointer
    lda 3,s
    sta PopUpDefinition::PopUpPointer + 2
    lda [PopUpDefinition::PopUpPointer]
    cmp #TITLE_LOGO
    beq IsLogo
    cmp #TITLE_LOGO_READY
    bne IsString

    ;; The title is the apple.
    IsLogo:
    pla
    pla
    lda #LOGO_TITLE_WIDTH
    sta 1,s
    bra StoreWidth

    ;; It is a text.
    IsString:
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    bra StoreWidth

    ;; A has the title's width.
    HasWidth:
    pha

    ;; The stack has it: goes to the menu's record.
    StoreWidth:
    jsr LoadPopUpMenu
    pla
    ldy #MENU_TITLE_WIDTH
    sta [PopUpDefinition::PopUpPointer],y
    ldy #MENU_FLAGS
    lda [PopUpDefinition::PopUpPointer],y
    and #$FFFF - MENU_FLAG_CACHED
    ora #MENU_FLAG_POP_UP
    sta [PopUpDefinition::PopUpPointer],y
    ldy #POP_UP_RECTANGLE
    jsr LoadRectangle
    lda PopUpDefinition::BoxBottom

    ; The rectangle has no bottom: finds the height from the font.
    bne CheckRight
    pea 0
    tdc
    clc
    adc #PopUpDefinition::FontAscent
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda PopUpDefinition::FontDescent
    clc
    adc #2
    sta PopUpDefinition::FontDescent
    clc
    adc PopUpDefinition::FontAscent
    adc #2
    sta PopUpDefinition::FontAscent
    adc PopUpDefinition::BoxTop
    sta PopUpDefinition::BoxBottom

    ;; Has it a right side?
    CheckRight:
    lda PopUpDefinition::BoxRight
    bne HasRectangle
    jsr UsePopUpMenu
    jsr LoadPopUpMenu
    pea 0
    pea 0
    ldy #MENU_ID
    lda [PopUpDefinition::PopUpPointer],y
    pha
    ldx #TOOL_CALC_MENU_SIZE
    jsl ToolDispatcher
    jsr LoadPopUpMenu
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher
    jsr LoadPopUpMenu
    ldy #POP_UP_TEMPLATE_TITLE_WIDTH
    lda [PopUpDefinition::Argument],y
    bne HasTitleWidth
    ldy #MENU_TITLE_WIDTH
    lda [PopUpDefinition::PopUpPointer],y

    ;; A has the width of the title: adds the menu's.
    HasTitleWidth:
    ldy #MENU_WIDTH
    clc
    adc [PopUpDefinition::PopUpPointer],y
    adc PopUpDefinition::BoxLeft
    sta PopUpDefinition::BoxRight

    ;; Stores the box, whose left side is behind the title.
    HasRectangle:
    inc PopUpDefinition::BoxBottom
    ldy #POP_UP_BOX
    jsr StoreRectangle
    ldy #POP_UP_TEMPLATE_TITLE_WIDTH
    lda [PopUpDefinition::Argument],y
    bne HasBoxLeft
    ldy #MENU_TITLE_WIDTH
    lda [PopUpDefinition::PopUpPointer],y

    ;; A has the title's width.
    HasBoxLeft:
    clc
    adc PopUpDefinition::BoxLeft
    ldy #POP_UP_BOX + 2
    sta [PopUpDefinition::ControlPointer],y
    ldy #MENU_TITLE_WIDTH
    sec
    sbc [PopUpDefinition::PopUpPointer],y
    sta PopUpDefinition::BoxLeft
    ldy #POP_UP_RECTANGLE
    jsr StoreRectangle
    ldy #POP_UP_TEMPLATE_COUNT
    lda [PopUpDefinition::Argument],y
    cmp #COUNT_TO_MENU
    beq NoValue
    ldy #POP_UP_TEMPLATE_VALUE
    lda [PopUpDefinition::Argument],y
    bra StoreValue

    ;; The template has no value.
    NoValue:
    lda #0

    ;; A has the ID of the chosen item.
    StoreValue:
    ldy #POP_UP_VALUE
    sta [PopUpDefinition::ControlPointer],y
    ldy #POP_UP_TEMPLATE_COUNT
    lda [PopUpDefinition::Argument],y
    cmp #COUNT_TO_VALUE
    beq NoColors
    ldy #POP_UP_TEMPLATE_COLORS
    lda [PopUpDefinition::Argument],y
    tax
    iny
    iny
    lda [PopUpDefinition::Argument],y
    bra StoreColors

    ;; The template has no colors.
    NoColors:
    lda #0
    tax

    ;; A and X have the reference.
    StoreColors:
    ldy #POP_UP_COLORS + 2
    sta [PopUpDefinition::ControlPointer],y
    dey
    dey
    txa
    sta [PopUpDefinition::ControlPointer],y
    lda #0
    tax
    rts
.endproc

;; The message for a place: is it in the control?
;; Out: A = <POP_UP_PART> or 0, X = 0
.proc TestPopUp
    pha
    pea 0
    tdc
    clc
    adc #PopUpDefinition::Argument
    pha
    ldy #POP_UP_RECTANGLE
    jsr LoadRectangle
    dec PopUpDefinition::BoxBottom
    jsr PushBox
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    beq Outside
    lda #POP_UP_PART
    bra HasPart

    ;; It isn't.
    Outside:
    lda #0

    ;; A has the part.
    HasPart:
    ldx #0
    rts
.endproc

;; The message for drawing: draws the title, the box and the chosen item. In an inactive control, every
;; second pixel gets the background's color then.
;; Out: A = 0, X = 0
.proc DrawPopUp
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_INVISIBLE
    beq IsVisible
    brl Exit

    ;; The control is visible.
    IsVisible:
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    and #MODE_640
    sta PopUpDefinition::ModeOrItem
    jsr UsePopUpMenu
    jsr LoadPopUpColors
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_NO_TITLE
    bne DrawBox
    jsr LoadPopUpMenu
    pea 0
    ldy #MENU_ID
    lda [PopUpDefinition::PopUpPointer],y
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher

    ;; Draws the box and the item.
    DrawBox:
    jsr DrawPopUpFrame
    ldx #0
    jsr DrawPopUpValue
    lda PopUpDefinition::Argument + 2
    bpl Finish
    pea FIRMWARE_BANK >> 16
    pea PopUpDimMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher
    ldy #POP_UP_RECTANGLE + 2
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::BoxLeft
    jsr PushBox
    pea FIRMWARE_BANK >> 16
    lda [PopUpDefinition::ColorPointer]
    and #$00F0
    asl a
    adc #PopUpPatterns & $FFFF
    pha
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea PopUpFullMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher

    ;; Has the menu bar from before be the current one.
    Finish:
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    lda #0
    tax
    rts
.endproc

;; The message for a new value: draws the box again.
.proc ShowNewValue
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    bit #POP_UP_INVISIBLE
    bne Exit
    jsr UsePopUpMenu
    jsr LoadPopUpColors
    ldx #$FFFF
    jsr DrawPopUpValue
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; The message for the mouse's button in the control: shows the menu, and takes the item that is chosen. An
;; argument of 0 is for dragging the whole control, which is left to the Control Manager.
;; Out: A = $FFFF if the message was handled, or 0, X = the part that was chosen or 0
.proc DragPopUp
    lda PopUpDefinition::Argument
    bne CanDrag
    lda #0
    tax
    rts

    ;; Highlights the title.
    CanDrag:
    jsr UsePopUpMenu
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_NO_TITLE
    bne ShowIt
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_KEEPS_TITLE
    bne ShowIt
    jsr LoadPopUpMenu
    pea $FFFF
    ldy #MENU_ID
    lda [PopUpDefinition::PopUpPointer],y
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher

    ;; Finds the box on the screen.
    ShowIt:
    ldy #POP_UP_BOX
    jsr LoadRectangle
    jsr PushBox
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_IN_WINDOW
    bne HasPort

    ; The menu may cover the whole screen.
    pha
    pha
    ldx #TOOL_GET_MENU_MGR_PORT
    jsl ToolDispatcher
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher

    ;; Calls <PopUpMenuSelect>.
    HasPort:
    pha
    ldy #POP_UP_VALUE
    lda [PopUpDefinition::ControlPointer],y
    pha
    lda PopUpDefinition::BoxLeft
    pha
    lda PopUpDefinition::BoxTop
    pha
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_TYPE_2
    pha
    ldy #POP_UP_MENU + 2
    lda [PopUpDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [PopUpDefinition::ControlPointer],y
    pha
    ldx #TOOL_POP_UP_MENU_SELECT
    jsl ToolDispatcher
    pla
    sta PopUpDefinition::ModeOrItem
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda PopUpDefinition::ModeOrItem
    beq CheckTitle
    ldy #POP_UP_VALUE
    sta [PopUpDefinition::ControlPointer],y
    jsr LoadPopUpColors
    pei (PopUpDefinition::ModeOrItem)
    ldx #$FFFF
    jsr DrawPopUpValue
    pla
    sta PopUpDefinition::ModeOrItem

    ;; Is the title highlighted?
    CheckTitle:
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_NO_TITLE
    bne Finish
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_KEEPS_TITLE
    bne Finish
    jsr LoadPopUpMenu
    pea 0
    ldy #MENU_ID
    lda [PopUpDefinition::PopUpPointer],y
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher

    ;; Has the menu bar from before be the current one.
    Finish:
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher
    lda PopUpDefinition::ModeOrItem
    beq NothingChosen
    ldx #POP_UP_PART
    bra HasPart

    ;; No item was chosen.
    NothingChosen:
    ldx #0

    ;; X has the part.
    HasPart:
    lda #$FFFF
    rts
.endproc

;; The message for a control that has moved: moves the box by the same distance.
;; Out: A = 0, X = 0
.proc MovePopUp
    ldy #POP_UP_BOX
    jsr PushRecordRectangle
    lda PopUpDefinition::Argument + 2
    pha
    lda PopUpDefinition::Argument
    pha
    ldx #TOOL_OFFSET_RECT
    jsl ToolDispatcher
    lda #0
    tax
    rts
.endproc

;; The message for an event: takes the item whose key was pressed.
;; Out: A = $FFFF for an event that was taken and 0 for others, X = the same
.proc PressPopUpKey
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    tax
    and #$FF00
    cmp #$FF00
    beq Refuse
    txa
    and #POP_UP_INVISIBLE
    bne Refuse
    lda PopUpDefinition::Argument + 2
    pha
    lda PopUpDefinition::Argument
    pha
    lda PopUpDefinition::ControlHandle + 2
    pha
    lda PopUpDefinition::ControlHandle
    pha
    ldx #TOOL_MENU_KEY
    jsl ToolDispatcher
    ldy #TASK_RECORD_DATA
    lda [PopUpDefinition::Argument],y
    bne HasItem
    brl Refuse

    ;; There is such an item.
    HasItem:
    ldy #POP_UP_VALUE
    sta [PopUpDefinition::ControlPointer],y
    jsr UsePopUpMenu
    jsr LoadPopUpColors
    ldx #$FFFF
    jsr DrawPopUpValue
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_NO_TITLE
    bne Finish
    jsr LoadPopUpMenu
    pea 0
    ldy #MENU_ID
    lda [PopUpDefinition::PopUpPointer],y
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher

    ;; Has the menu bar from before be the current one.
    Finish:
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher
    lda #$FFFF
    tax
    rts

    ;; The event isn't for this control.
    Refuse:
    lda #0
    tax
    rts
.endproc

;; The message for a window that has become active or no longer is: has the control be drawn again.
;; Out: A = 0, X = 0
.proc UpdatePopUp
    ldy #POP_UP_RECTANGLE
    jsr PushRecordRectangle
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher
    tax
    rts
.endproc

;; GetPopUpDefProc: gives the address of <PopUpDefinition>.
;; Out: A = 0, carry = clear
.proc GetPopUpDefProc
    ;; The caller's result.
    Procedure = $07

    lda #PopUpDefinition & $FFFF
    sta Procedure,s
    lda #FIRMWARE_BANK >> 16
    sta Procedure + 2,s
    lda #0
    clc
    rtl
.endproc

;; Loads the pointer to the menu's record.
.proc LoadPopUpMenu
    ldy #POP_UP_MENU
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::PopUpPointer
    iny
    iny
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::PopUpPointer + 2
    lda [PopUpDefinition::PopUpPointer]
    tax
    ldy #HANDLE_BLOCK + 2
    lda [PopUpDefinition::PopUpPointer],y
    sta PopUpDefinition::PopUpPointer + 2
    stx PopUpDefinition::PopUpPointer
    rts
.endproc

;; Loads the pointer to the control's color table, or to <PopUpColors>.
.proc LoadPopUpColors
    ldy #POP_UP_COLORS + 2
    lda [PopUpDefinition::ControlPointer],y
    dey
    dey
    ora [PopUpDefinition::ControlPointer],y
    beq IsStandard
    ldy #POP_UP_COLORS
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::ColorPointer
    iny
    iny
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::ColorPointer + 2
    ldy #POP_UP_MORE_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #COLORS_KIND_MASK
    beq Exit
    bit #COLORS_HANDLE
    bne FromHandle
    pha
    pha
    pea RESOURCE_CONTROL_COLORS
    lda PopUpDefinition::ColorPointer + 2
    pha
    lda PopUpDefinition::ColorPointer
    pha
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta PopUpDefinition::ColorPointer
    pla
    sta PopUpDefinition::ColorPointer + 2

    ;; The variable has a handle.
    FromHandle:
    ldy #2
    lda [PopUpDefinition::ColorPointer],y
    tax
    lda [PopUpDefinition::ColorPointer]
    sta PopUpDefinition::ColorPointer
    stx PopUpDefinition::ColorPointer + 2
    rts

    ;; The control has no table.
    IsStandard:
    lda #PopUpColors & $FFFF
    sta PopUpDefinition::ColorPointer
    lda #FIRMWARE_BANK >> 16
    sta PopUpDefinition::ColorPointer + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws the chosen item in the box.
;; In: X = $FFFF to erase the box first
.proc DrawPopUpValue
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_NO_RESULT
    beq IsShown
    brl Exit

    ;; The item is drawn in the box.
    IsShown:
    txa
    bpl FindIt
    jsr ErasePopUpBox

    ;; Finds the item.
    FindIt:
    pha
    pha
    ldy #POP_UP_VALUE
    lda [PopUpDefinition::ControlPointer],y
    beq NoSuchItem
    pha
    ldx #TOOL_GET_M_ITEM
    jsl ToolDispatcher
    bcc HasTitle

    ;; It isn't there.
    NoSuchItem:
    pla
    pla
    brl ClearPopUpValue

    ;; The stack has the reference to its title.
    HasTitle:
    pla
    sta PopUpDefinition::ItemString
    pla
    sta PopUpDefinition::ItemString + 2
    stz PopUpDefinition::TitleHandle
    stz PopUpDefinition::TitleHandle + 2
    pea 0
    ldy #POP_UP_VALUE
    lda [PopUpDefinition::ControlPointer],y
    pha
    ldx #TOOL_GET_M_ITEM_FLAG
    jsl ToolDispatcher
    pla
    and #TITLE_KIND_MASK
    beq HasString
    bpl LockIt

    ; The title is a resource.
    pha
    pha
    pea RESOURCE_PASCAL_STRING
    pei (PopUpDefinition::ItemString + 2)
    pei (PopUpDefinition::ItemString)
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta PopUpDefinition::ItemString
    pla
    sta PopUpDefinition::ItemString + 2

    ;; Locks the title's block.
    LockIt:
    lda PopUpDefinition::ItemString
    sta PopUpDefinition::TitleHandle
    lda PopUpDefinition::ItemString + 2
    sta PopUpDefinition::TitleHandle + 2
    ldy #HANDLE_ATTRIBUTES
    lda [PopUpDefinition::TitleHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [PopUpDefinition::TitleHandle],y
    ldy #HANDLE_BLOCK + 2
    lda [PopUpDefinition::TitleHandle],y
    sta PopUpDefinition::ItemString + 2
    lda [PopUpDefinition::TitleHandle]
    sta PopUpDefinition::ItemString
    jsr LoadPopUpColors

    ;; ItemString has the pointer. Has the drawing stay in the box.
    HasString:
    jsr PushBox
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_FORE_COLOR
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_FACE
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_MODE
    jsl ToolDispatcher
    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_CLIP_HANDLE
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_SET_CLIP_HANDLE
    jsl ToolDispatcher
    jsr PushBox
    ldx #TOOL_CLIP_RECT
    jsl ToolDispatcher
    jsr PushBox
    pea $FFFF - 1
    pea $FFFF
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    lda [PopUpDefinition::ColorPointer]
    and #$000F
    pha
    asl a
    asl a
    asl a
    asl a
    ora 1,s
    sta 1,s
    xba
    ora 1,s
    sta 1,s
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pha
    ldy #POP_UP_VALUE
    lda [PopUpDefinition::ControlPointer],y
    pha
    ldx #TOOL_GET_M_ITEM_STYLE
    jsl ToolDispatcher
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    pha
    pha
    pha
    pha
    tsc
    inc a
    pea 0
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    ply
    pla
    ply
    ply
    clc
    adc #2
    pha
    ldy #POP_UP_FLAGS
    lda [PopUpDefinition::ControlPointer],y
    and #POP_UP_RESULT_AT_RIGHT
    beq AtLeft
    pha
    pei (PopUpDefinition::ItemString + 2)
    pei (PopUpDefinition::ItemString)
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    lda PopUpDefinition::BoxRight
    sec
    sbc 1,s
    sbc #3
    bra HasColumn

    ;; The item is at the left, with room for the mark.
    AtLeft:
    pha
    pea 'W'
    ldx #TOOL_CHAR_WIDTH
    jsl ToolDispatcher
    lda 1,s
    ror a
    clc
    adc 1,s
    adc PopUpDefinition::BoxLeft

    ;; A has the text's column.
    HasColumn:
    tax
    pla
    lda PopUpDefinition::BoxBottom
    sec
    sbc 1,s
    ply
    phx
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    lda PopUpDefinition::ItemString + 2
    pha
    lda PopUpDefinition::ItemString
    pha
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    lda PopUpDefinition::TitleHandle
    ora PopUpDefinition::TitleHandle + 2
    beq Restore
    ldy #HANDLE_ATTRIBUTES
    lda [PopUpDefinition::TitleHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [PopUpDefinition::TitleHandle],y

    ;; Has the clipping region, the colors and the text's mode and style be as before.
    Restore:
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    ldx #TOOL_SET_CLIP_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Has no item be chosen.
.proc ClearPopUpValue
    ldy #POP_UP_VALUE
    lda #0
    sta [PopUpDefinition::ControlPointer],y
    rts
.endproc

;; Draws the box, with its frame and its shadow.
.proc DrawPopUpFrame
    jsr ErasePopUpBox
    ldx #1
    lda PopUpDefinition::ModeOrItem
    beq HasWidth
    inx

    ;; X has the width of an upright line.
    HasWidth:
    phx
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    ldy #4
    lda [PopUpDefinition::ColorPointer],y
    and #$00F0
    asl a
    adc #PopUpPatterns & $FFFF
    pha
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    jsr PushBox
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    ldy PopUpDefinition::BoxRight
    phy
    lda PopUpDefinition::BoxTop
    clc
    adc #4
    pha
    phy
    ldx PopUpDefinition::BoxBottom
    phx
    lda PopUpDefinition::BoxLeft
    clc
    adc #5
    pha
    phx
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    lda #1
    ldx PopUpDefinition::ModeOrItem
    beq HasShadow
    inc a

    ;; A has the width again.
    HasShadow:
    asl a
    pha
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    rts
.endproc

;; Finds the box without its shadow, and fills the inside with the background's color. ModeOrItem of <PopUpDefinition>
;; says if the screen has 640 columns.
.proc ErasePopUpBox
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    and #MODE_640
    sta PopUpDefinition::ModeOrItem
    ldy #POP_UP_BOX
    jsr LoadRectangle
    ldy PopUpDefinition::BoxRight
    dey
    dey
    lda PopUpDefinition::ModeOrItem
    beq HasRight
    dey
    dey

    ;; Y has the right side.
    HasRight:
    sty PopUpDefinition::BoxRight
    dec PopUpDefinition::BoxBottom
    jsr PushBox
    ldx #1
    lda PopUpDefinition::ModeOrItem
    beq HasInside
    inx

    ;; X has the width of an upright line.
    HasInside:
    phx
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr PushBox
    pea FIRMWARE_BANK >> 16
    lda [PopUpDefinition::ColorPointer]
    and #$00F0
    asl a
    adc #PopUpPatterns & $FFFF
    pha
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    jsr PushBox
    ldx #$FFFF
    lda PopUpDefinition::ModeOrItem
    beq HasOutside
    dex

    ;; X has the same with the other sign.
    HasOutside:
    phx
    pea $FFFF
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Has the control be the current menu bar. The one from before stays on the stack, under the return address.
.proc UsePopUpMenu
    ;; The return address.
    KeptReturn = $11

    pla
    sta KeptReturn
    pha
    pha
    ldx #TOOL_GET_MENU_BAR
    jsl ToolDispatcher
    lda PopUpDefinition::ControlHandle + 2
    pha
    lda PopUpDefinition::ControlHandle
    pha
    ldx #TOOL_SET_MENU_BAR
    jsl ToolDispatcher
    lda KeptReturn
    pha
    rts
.endproc

;; Copies a rectangle of the control's record to BoxTop.
;; In: Y = its place in the record
.proc LoadRectangle
    ldx #0

    ;; Copies a word.
    NextWord:
    lda [PopUpDefinition::ControlPointer],y
    sta PopUpDefinition::BoxTop,x
    iny
    iny
    inx
    inx
    cpx #8
    bcc NextWord
    rts
.endproc

;; Copies BoxTop to a rectangle of the control's record.
;; In: Y = its place in the record
.proc StoreRectangle
    ldx #0

    ;; Copies a word.
    NextWord:
    lda PopUpDefinition::BoxTop,x
    sta [PopUpDefinition::ControlPointer],y
    iny
    iny
    inx
    inx
    cpx #8
    bcc NextWord
    rts
.endproc

;; Pushes the pointer to the rectangle at BoxTop, under the return address.
.proc PushBox
    ply
    pea 0
    tdc
    clc
    adc #PopUpDefinition::BoxTop
    pha
    phy
    rts
.endproc

;; Pushes the pointer to a rectangle of the control's record, under the return address.
;; In: Y = its place in the record
.proc PushRecordRectangle
    plx
    tya
    clc
    adc PopUpDefinition::ControlPointer
    tay
    lda PopUpDefinition::ControlPointer + 2
    adc #0
    pha
    phy
    phx
    rts
.endproc

;; The patterns of the 16 colors, as in <MenuPatterns>.
PopUpPatterns:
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
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The mask of a pen that draws every second pixel.
PopUpDimMask:
    .byte $55, $AA, $55, $AA, $55, $AA, $55, $AA

;; The mask of a pen that draws all.
PopUpFullMask:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The standard colors of a pop-up menu: what isn't selected, what is, and the outline.
PopUpColors:
    .word $00F0, $000F, $0000
