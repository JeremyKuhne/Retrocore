; retrocore: style=strict
;; The calls for modeless dialogs, those that edit, and those that draw a dialog.

;; IsDialogEvent: puts 1 in the caller's result if an event is for a modeless dialog, or an update or an activation of
;; any dialog.
;; Out: A = 0, carry = clear
.proc IsDialogEvent
    ;; The pointer to the window of a click.
    ClickedWindow = $00

    ;; The pointer to the window in front.
    FrontPointer = $04

    ;; The pointer to the event's record.
    EventRecord = $0E

    ;; 1 for such an event, or 0.
    Result = $12

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    stz Result
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    lda 1,s
    sta FrontPointer
    lda 3,s
    sta FrontPointer + 2
    pea KIND_MODELESS
    jsl FIRMWARE_BANK + CheckKind
    bcs NoDialog
    ldy #EVENT_KIND
    lda [EventRecord],y
    cmp #EVENTS_KNOWN
    bcs Leave
    cmp #EVENT_ACTIVATE
    beq CheckWindow
    cmp #EVENT_UPDATE
    beq CheckWindow
    cmp #EVENT_MOUSE_DOWN
    bne Take
    pha
    pea 0
    tdc
    clc
    adc #ClickedWindow
    pha
    ldy #EVENT_PLACE + 2
    lda [EventRecord],y
    pha
    ldy #EVENT_PLACE
    lda [EventRecord],y
    pha
    ldx #TOOL_FIND_WINDOW
    jsl ToolDispatcher
    pla
    and #WINDOW_CODE_MASK
    tax
    lda ClickedWindow
    cmp FrontPointer
    bne End
    lda ClickedWindow + 2
    cmp FrontPointer + 2
    bne End
    cpx #WINDOW_CONTENT
    bne End

    ;; It is for one.
    Take:
    lda #1
    sta Result

    ;; The kind isn't one for dialogs.
    Leave:
    bra End

    ;; The window in front isn't a modeless dialog: only updates and activations can be for one.
    NoDialog:
    ldy #EVENT_KIND
    lda [EventRecord],y
    cmp #EVENT_ACTIVATE
    beq CheckWindow
    cmp #EVENT_UPDATE
    bne End

    ;; Is the event's window a dialog, of either kind?
    CheckWindow:
    ldy #EVENT_MESSAGE + 2
    lda [EventRecord],y
    pha
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    pha
    pea KIND_MODELESS
    jsl FIRMWARE_BANK + CheckKind
    bcc Take
    ldy #EVENT_MESSAGE + 2
    lda [EventRecord],y
    pha
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    pha
    pea KIND_MODAL
    jsl FIRMWARE_BANK + CheckKind
    bcc Take

    ;; Ends the call.
    End:
    lda #0
    ldx #8
    jmp EndWithTwoWords
.endproc

;; DialogSelect: does what an event for a modeless dialog needs, and gives the item that the user has clicked or typed
;; in.
;; Out: A = 0, carry = clear
.proc DialogSelect
    ;; The pointer to the dialog.
    Dialog = $00

    ;; 1 if the window in front is a modeless dialog.
    IsDialog = $04

    ;; The handle of the item's control.
    ControlHandle = $06

    ;; The pointer to its record.
    ControlPointer = $0A

    ;; The part of the control.
    Part = $0E

    ;; The pointer to the program's port.
    KeptPort = $10

    ;; The pointer to the place for the item's number.
    ItemPointer = $1A

    ;; The pointer to the place for the pointer to the dialog.
    DialogPointer = $1E

    ;; The pointer to the event's record.
    EventRecord = $22

    ;; Not 0 for an item that isn't disabled.
    Result = $26

    tsc
    sec
    sbc #$0014
    tcs
    phd
    inc a
    tcd
    lda #0
    sta Result
    sta [ItemPointer]
    sta IsDialog
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta KeptPort
    pla
    sta KeptPort + 2
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    lda 1,s
    sta Dialog
    sta [DialogPointer]
    lda 3,s
    sta Dialog + 2
    ldy #2
    sta [DialogPointer],y
    pea KIND_MODELESS
    jsl FIRMWARE_BANK + CheckKind
    bcs DoEvent
    lda #1
    sta IsDialog
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    lda Dialog + 2
    pha
    lda Dialog
    pha
    jsl FIRMWARE_BANK + BlinkCaret
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda EventRecord + 2
    pha
    lda EventRecord
    pha
    lda ItemPointer + 2
    pha
    lda ItemPointer
    pha
    jsl FIRMWARE_BANK + FilterEvent
    pla
    beq DoEvent
    sta Result
    bra SelectEnd

    ;; Goes to what the kind of the event needs. The table has the addresses less one, for the rts.
    DoEvent:
    ldy #EVENT_KIND
    lda [EventRecord],y
    asl a
    tax
    lda FIRMWARE_BANK + SelectEvents,x
    pha
    rts
.endproc

;; Where <DialogSelect> goes for the kinds of events, from 0 to 15: a click, a key, a key that repeats, an update and
;; an activation have something to do.
SelectEvents:
    .word SelectEnd - 1
    .word SelectClick - 1
    .word SelectEnd - 1
    .word SelectKey - 1
    .word SelectEnd - 1
    .word SelectKey - 1
    .word SelectUpdate - 1
    .word SelectEnd - 1
    .word SelectActivate - 1
    .word SelectEnd - 1
    .word SelectEnd - 1
    .word SelectEnd - 1
    .word SelectEnd - 1
    .word SelectEnd - 1
    .word SelectEnd - 1
    .word SelectEnd - 1

;; Ends <DialogSelect>, with the program's port.
.proc SelectEnd
    lda DialogSelect::KeptPort + 2
    pha
    lda DialogSelect::KeptPort
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda #0
    pld
    tay
    lda 25,s
    sta 37,s
    lda 23,s
    sta 35,s
    lda 21,s
    sta 33,s
    tsc
    clc
    adc #$0020
    tcs
    tya
    cmp #1
    rtl
.endproc

;; Finds the item of a click, as <ModalClick> does.
.proc SelectClick
    lda DialogSelect::IsDialog
    beq SelectEnd
    pha
    lda DialogSelect::DialogPointer + 2
    pha
    lda DialogSelect::DialogPointer
    pha
    ldy #EVENT_PLACE + 2
    lda [DialogSelect::EventRecord],y
    pha
    ldy #EVENT_PLACE
    lda [DialogSelect::EventRecord],y
    pha
    ldx #TOOL_FIND_WINDOW
    jsl ToolDispatcher
    pla
    and #WINDOW_CODE_MASK
    tax
    lda [DialogSelect::DialogPointer]
    cmp DialogSelect::Dialog
    bne SelectEnd
    ldy #2
    lda [DialogSelect::DialogPointer],y
    cmp DialogSelect::Dialog + 2
    bne SelectEnd
    cpx #WINDOW_CONTENT
    beq FindItem
    brl SelectEnd

    ;; Is it in a control?
    FindItem:
    pha
    pea 0
    tdc
    clc
    adc #DialogSelect::ControlHandle
    pha
    ldy #EVENT_PLACE + 2
    lda [DialogSelect::EventRecord],y
    pha
    ldy #EVENT_PLACE
    lda [DialogSelect::EventRecord],y
    pha
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    sta DialogSelect::Part
    bne InControl
    brl SelectEnd

    ;; Is the control an item?
    InControl:
    lda [DialogSelect::ControlHandle]
    sta DialogSelect::ControlPointer
    ldy #2
    lda [DialogSelect::ControlHandle],y
    sta DialogSelect::ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [DialogSelect::ControlPointer],y
    bne InItem
    brl SelectEnd

    ;; In a line to edit, LineEdit selects.
    InItem:
    lda DialogSelect::Part
    cmp #PART_EDIT_LINE
    bne CheckText
    lda DialogSelect::EventRecord + 2
    pha
    lda DialogSelect::EventRecord
    pha
    ldy #ITEM_DESCRIPTION + 2
    lda [DialogSelect::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [DialogSelect::ControlPointer],y
    pha
    ldx #TOOL_LE_CLICK
    jsl ToolDispatcher
    brl SelectItem

    ;; A text, an icon or what the program draws needs no more.
    CheckText:
    lda DialogSelect::Part
    cmp #PART_STATIC_TEXT
    beq TakeClick
    cmp #PART_USER_ITEM
    beq TakeClick
    cmp #PART_LONG_TEXT
    beq TakeClick
    cmp #PART_LONG_TEXT_2
    beq TakeClick
    cmp #PART_ICON
    bne CheckPart

    ;; The item may be one to give.
    TakeClick:
    brl SelectItem

    ;; Is it in a part of a scroll bar?
    CheckPart:
    lda DialogSelect::Part
    cmp #PART_UP
    beq TrackScroll
    cmp #PART_DOWN
    beq TrackScroll
    cmp #PART_PAGE_UP
    beq TrackScroll
    cmp #PART_PAGE_DOWN
    beq TrackScroll
    cmp #PART_THUMB
    beq TrackScroll
    pha
    ldy #EVENT_PLACE + 2
    lda [DialogSelect::EventRecord],y
    pha
    ldy #EVENT_PLACE
    lda [DialogSelect::EventRecord],y
    pha
    lda #$FFFF
    pha
    pha
    lda DialogSelect::ControlHandle + 2
    pha
    lda DialogSelect::ControlHandle
    pha
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    sta DialogSelect::Part
    beq Nothing
    brl SelectItem

    ;; A scroll bar scrolls while the button is down.
    TrackScroll:
    pha
    ldy #EVENT_PLACE + 2
    lda [DialogSelect::EventRecord],y
    pha
    ldy #EVENT_PLACE
    lda [DialogSelect::EventRecord],y
    pha
    pea FIRMWARE_BANK >> 16
    pea ScrollItem
    lda DialogSelect::ControlHandle + 2
    pha
    lda DialogSelect::ControlHandle
    pha
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    sta DialogSelect::Part
    beq Nothing
    brl SelectItem

    ;; There is no item.
    Nothing:
    brl SelectEnd
.endproc

;; Gives a key to the line to edit with the caret, as <ModalKey> does. With Apple down it reads the word at the start
;; of the record, so that the arrows don't get there.
.proc SelectKey
    lda DialogSelect::IsDialog
    bne HasDialog
    brl Nothing

    ;; The window in front is a modeless dialog.
    HasDialog:
    ldy #DIALOG_EDITED
    lda [DialogSelect::Dialog],y
    bne HasLine
    brl Nothing

    ;; One line has the caret.
    HasLine:
    tax
    pha
    pha
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    pla
    sta DialogSelect::ControlHandle
    pla
    sta DialogSelect::ControlHandle + 2
    lda DialogSelect::ControlHandle
    bne CheckTab
    lda DialogSelect::ControlHandle + 2
    bne CheckTab
    brl Nothing

    ;; Is the key Tab?
    CheckTab:
    ldy #EVENT_MESSAGE
    lda [DialogSelect::EventRecord],y
    and #$00FF
    cmp #KEY_TAB
    bne CheckCommand
    pha
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    lda DialogSelect::ControlHandle + 2
    pha
    lda DialogSelect::ControlHandle
    pha
    jsl FIRMWARE_BANK + FindNextLine
    plx
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    phx
    pea 0
    pea TEXT_END
    ldx #TOOL_SELECT_I_TEXT
    jsl ToolDispatcher
    brl Nothing

    ;; With Apple, only the arrows are for the line.
    CheckCommand:
    ldy #EVENT_MODIFIERS
    lda [DialogSelect::EventRecord],y
    and #MODIFIER_APPLE
    beq GiveKey
    ldy #EVENT_MESSAGE
    lda [DialogSelect::EventRecord]
    and #$007F
    cmp #KEY_LEFT
    beq GiveKey
    cmp #KEY_RIGHT
    beq GiveKey
    brl Nothing

    ;; Gives the key to LineEdit.
    GiveKey:
    lda [DialogSelect::ControlHandle]
    sta DialogSelect::ControlPointer
    ldy #2
    lda [DialogSelect::ControlHandle],y
    sta DialogSelect::ControlPointer + 2
    ldy #EVENT_MESSAGE
    lda [DialogSelect::EventRecord],y
    and #$00FF
    pha
    ldy #EVENT_MODIFIERS
    lda [DialogSelect::EventRecord],y
    pha
    ldy #ITEM_DESCRIPTION + 2
    lda [DialogSelect::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [DialogSelect::ControlPointer],y
    pha
    ldx #TOOL_LE_KEY
    jsl ToolDispatcher
    brl SelectItem

    ;; There is no item.
    Nothing:
    brl SelectEnd
.endproc

;; Draws the dialog of the event.
.proc SelectUpdate
    jsr StoreWindow
    lda [DialogSelect::DialogPointer]
    sta DialogSelect::Dialog
    ldy #2
    lda [DialogSelect::DialogPointer],y
    sta DialogSelect::Dialog + 2
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    ldx #TOOL_BEGIN_UPDATE
    jsl ToolDispatcher
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    ldx #TOOL_DRAW_DIALOG
    jsl ToolDispatcher
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    ldx #TOOL_END_UPDATE
    jsl ToolDispatcher
    brl SelectEnd
.endproc

;; Has the line to edit show or hide its caret, as the dialog comes to the front or leaves it.
.proc SelectActivate
    jsr StoreWindow
    lda [DialogSelect::DialogPointer]
    sta DialogSelect::Dialog
    ldy #2
    lda [DialogSelect::DialogPointer],y
    sta DialogSelect::Dialog + 2
    ldy #DIALOG_EDITED
    lda [DialogSelect::Dialog],y
    bne HasLine
    brl SelectEnd

    ;; The dialog has one.
    HasLine:
    tax
    pha
    pha
    lda DialogSelect::Dialog + 2
    pha
    lda DialogSelect::Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NoItem
    pla
    sta DialogSelect::ControlHandle
    pla
    sta DialogSelect::ControlHandle + 2
    lda [DialogSelect::ControlHandle]
    sta DialogSelect::ControlPointer
    ldy #2
    lda [DialogSelect::ControlHandle],y
    sta DialogSelect::ControlPointer + 2
    ldy #ITEM_DESCRIPTION + 2
    lda [DialogSelect::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [DialogSelect::ControlPointer],y
    pha
    ldy #EVENT_MODIFIERS
    lda [DialogSelect::EventRecord],y
    and #MODIFIER_ACTIVE
    bne Activate
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher
    bra End

    ;; The dialog comes to the front.
    Activate:
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher

    ;; Goes on.
    End:
    brl SelectEnd

    ;; There is no such item.
    NoItem:
    plx
    plx
    bra End
.endproc

;; Puts the pointer to the event's window in the caller's place for the dialog.
.proc StoreWindow
    plx
    ldy #EVENT_MESSAGE
    lda [DialogSelect::EventRecord],y
    sta [DialogSelect::DialogPointer]
    iny
    iny
    lda [DialogSelect::EventRecord],y
    ldy #2
    sta [DialogSelect::DialogPointer],y
    phx
    rts
.endproc

;; Gives an item, unless it is disabled.
.proc SelectItem
    lda [DialogSelect::ControlHandle]
    sta DialogSelect::ControlPointer
    ldy #2
    lda [DialogSelect::ControlHandle],y
    sta DialogSelect::ControlPointer + 2
    ldy #ITEM_TYPE
    lda [DialogSelect::ControlPointer],y
    and #ITEM_DISABLED
    bne End
    ldy #ITEM_NUMBER
    lda [DialogSelect::ControlPointer],y
    sta [DialogSelect::ItemPointer]
    lda #1
    sta DialogSelect::Result

    ;; Ends the call.
    End:
    brl SelectEnd
.endproc

;; DrawDialog: draws the items of a dialog.
;; Out: A = 0, carry = clear
.proc DrawDialog
    ;; The pointer to the dialog.
    Dialog = $06

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_DRAW_CONTROLS
    jsl ToolDispatcher
    ldx #0
    jmp EndWithTwoWords
.endproc

;; UpdateDialog: draws the items of a dialog within a region.
;; Out: A = the error or 0, carry = set for an error
.proc UpdateDialog
    ;; The pointer to the program's port.
    KeptPort = $00

    ;; The handle of a region with the port's clip region.
    KeptClip = $04

    ;; The handle of the region.
    Region = $0E

    ;; The pointer to the dialog.
    Dialog = $12

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta KeptPort
    pla
    sta KeptPort + 2
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta KeptClip
    pla
    sta KeptClip + 2
    lda KeptClip + 2
    pha
    lda KeptClip
    pha
    ldx #TOOL_GET_CLIP
    jsl ToolDispatcher
    lda Region + 2
    pha
    lda Region
    pha
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_DRAW_DIALOG
    jsl ToolDispatcher
    bcc Well
    pha
    bra Restore

    ;; There was no error.
    Well:
    lda #0
    pha

    ;; Sets the clip region and the port again.
    Restore:
    lda KeptClip + 2
    pha
    lda KeptClip
    pha
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    lda KeptClip + 2
    pha
    lda KeptClip
    pha
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    lda KeptPort + 2
    pha
    lda KeptPort
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pla
    ldx #8
    jmp EndWithFourWords
.endproc

;; DlgCut: cuts the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
.proc DlgCut
    ldx #0
    bra DlgDelete::Do
.endproc

;; DlgCopy: copies the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
.proc DlgCopy
    ldx #1
    bra DlgDelete::Do
.endproc

;; DlgPaste: pastes over the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
.proc DlgPaste
    ldx #2
    bra DlgDelete::Do
.endproc

;; DlgDelete: deletes the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
.proc DlgDelete
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the dialog.
    Dialog = $0E

    ldx #3

    ;; X has the number of LineEdit's call after <LECut>.
    Do:
    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    phx
    ldy #DIALOG_EDITED
    lda [Dialog],y
    bne HasLine
    plx
    lda #ERROR_NO_ITEM
    bra End

    ;; One line has the caret.
    HasLine:
    tax
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NoItem
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    plx
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    pha
    txa
    clc
    adc #FIRST_CALL_FUNCTION
    xba
    tax
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithTwoWords

    ;; There is no such item.
    NoItem:
    plx
    plx
    plx
    bra End
.endproc

;; Finds the handle of a window's record. The record starts 4 bytes before the window's pointer.
;; In: A = the low word of the pointer, Y = its high word
;; Out: A = the low word of the handle or 0, Y = its high word
.proc FindRecord
    sec
    sbc #4
    bcs Find
    dey

    ;; The pointer is right.
    Find:
    pea 0
    pea 0
    phy
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    pla
    ply
    rts
.endproc
