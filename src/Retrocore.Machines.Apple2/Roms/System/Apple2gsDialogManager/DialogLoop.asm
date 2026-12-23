; retrocore: style=strict
;; The calls that have the user answer a modal dialog.

;; ModalDialog2: does what <ModalDialog> does, and gives the part of the control too.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
.proc ModalDialog2
    ;; The pointer to the tool set's direct page.
    Page = $00

    ;; The pointer to the program's routine for events, or 0.
    Filter = $0A

    ;; The number of the item.
    Result = $0E

    ;; The part of its control.
    ResultPart = $10

    tay
    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    stz Result
    stz ResultPart
    sty Page
    stz Page + 2
    lda #0
    ldy #PAGE_LAST_HIGH
    sta [Page],y
    pha
    lda Filter + 2
    pha
    lda Filter
    pha
    ldx #TOOL_MODAL_DIALOG
    jsl ToolDispatcher
    bcs Fail
    pla
    sta Result
    ldy #PAGE_LAST_HIGH
    lda [Page],y
    sta ResultPart
    lda #0

    ;; Ends the call.
    End:
    ldx #4
    jmp EndWithTwoWords

    ;; Ends with the error.
    Fail:
    plx
    bra End
.endproc

;; ModalDialog: takes the events for the dialog in front until the user has clicked an item that isn't disabled or
;; typed in one, or a filter has given one.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
.proc ModalDialog
    ;; The record of an event.
    EventRecord = $00

    ;; The pointer to the window of a click.
    ClickedWindow = $10

    ;; The pointer to the dialog.
    Dialog = $14

    ;; <FindWindow>'s code for the place of a click.
    WindowPart = $18

    ;; The handle of the item's control.
    ControlHandle = $1A

    ;; The pointer to its record.
    ControlPointer = $1E

    ;; The part of the control.
    Part = $22

    ;; The pointer to the tool set's direct page.
    Page = $24

    ;; The pointer to the program's port.
    KeptPort = $28

    ;; The pointer to the program's routine for events, or 0. With <FILTER_AND_DEFAULT>, the default filter follows.
    Filter = $32

    ;; The number of the item.
    Result = $36

    tay
    tsc
    sec
    sbc #44
    tcs
    phd
    inc a
    tcd
    sty Page
    stz Page + 2
    stz Result
    stz Part
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    lda 1,s
    sta Dialog
    lda 3,s
    sta Dialog + 2
    pea KIND_MODAL
    jsl FIRMWARE_BANK + CheckKind
    bcc Start
    lda #ERROR_NOT_MODAL
    brl ModalGoOn::End

    ;; It is a modal dialog.
    Start:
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
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher

    ;; The desk accessories get time, the caret blinks, and the next event comes.
    NextEvent:
    ldx #TOOL_SYSTEM_TASK
    jsl ToolDispatcher
    lda Dialog + 2
    pha
    lda Dialog
    pha
    jsl FIRMWARE_BANK + BlinkCaret
    pha
    pea EVENT_ALL
    pea 0
    tdc
    clc
    adc #EventRecord
    pha
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    pla
    lda Filter
    bne CallFilter
    lda Filter + 1
    beq CallDefault

    ;; Calls the program's filter.
    CallFilter:
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    pea 0
    tdc
    clc
    adc #EventRecord
    pha
    pea 0
    tdc
    clc
    adc #Result
    pha
    lda Filter
    ldx Filter + 1
    jsl FIRMWARE_BANK + CallPointer
    pla
    bne ModalGoOn::Finish
    lda Filter + 2
    and #FILTER_AND_DEFAULT
    beq DoEvent

    ;; Calls the default filter.
    CallDefault:
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    pea 0
    tdc
    clc
    adc #EventRecord
    pha
    pea 0
    tdc
    clc
    adc #Result
    pha
    jsl FIRMWARE_BANK + FilterEvent
    pla
    bne ModalGoOn::Finish

    ;; Goes to what the kind of the event needs. The table has the addresses less one, for the rts.
    DoEvent:
    lda EventRecord
    asl a
    tax
    lda FIRMWARE_BANK + ModalEvents,x
    pha
    rts
.endproc

;; Where <ModalDialog> goes for the kinds of events, from 0 to 15: a click, a key, a key that repeats, an update and
;; an activation have something to do.
ModalEvents:
    .word ModalDialog::NextEvent - 1
    .word ModalClick - 1
    .word ModalDialog::NextEvent - 1
    .word ModalKey - 1
    .word ModalDialog::NextEvent - 1
    .word ModalKey - 1
    .word ModalUpdate - 1
    .word ModalDialog::NextEvent - 1
    .word ModalActivate - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1
    .word ModalDialog::NextEvent - 1

;; Goes on with the next event, or ends <ModalDialog> with an item.
.proc ModalGoOn
    lda ModalDialog::Result
    bne Finish
    brl ModalDialog::NextEvent

    ;; Sets the program's port again, and stores the part for <ModalDialog2>.
    Finish:
    lda ModalDialog::KeptPort + 2
    pha
    lda ModalDialog::KeptPort
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda ModalDialog::Part
    ldy #PAGE_LAST_HIGH
    sta [ModalDialog::Page],y
    lda #0

    ;; Ends the call.
    End:
    ldx #44
    jmp EndWithTwoWords
.endproc

;; Finds the item of a click and, but for texts, icons and what the program draws, follows the mouse's button in it.
.proc ModalClick
    pha
    pea 0
    tdc
    clc
    adc #ModalDialog::ClickedWindow
    pha
    lda ModalDialog::EventRecord + 12
    pha
    lda ModalDialog::EventRecord + 10
    pha
    ldx #TOOL_FIND_WINDOW
    jsl ToolDispatcher
    pla
    and #WINDOW_CODE_MASK
    sta ModalDialog::WindowPart
    lda ModalDialog::ClickedWindow
    cmp ModalDialog::Dialog
    bne OtherWindow
    lda ModalDialog::ClickedWindow + 2
    cmp ModalDialog::Dialog + 2
    beq InDialog

    ;; The click is somewhere else.
    OtherWindow:
    brl ClickOutside

    ;; It is in the dialog. Is it in its contents?
    InDialog:
    lda ModalDialog::WindowPart
    cmp #WINDOW_CONTENT
    beq FindItem
    brl Nothing

    ;; Is it in a control?
    FindItem:
    pha
    pea 0
    tdc
    clc
    adc #ModalDialog::ControlHandle
    pha
    lda ModalDialog::EventRecord + 12
    pha
    lda ModalDialog::EventRecord + 10
    pha
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    sta ModalDialog::Part
    bne InControl
    brl Nothing

    ;; Is the control an item?
    InControl:
    lda [ModalDialog::ControlHandle]
    sta ModalDialog::ControlPointer
    ldy #2
    lda [ModalDialog::ControlHandle],y
    sta ModalDialog::ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [ModalDialog::ControlPointer],y
    bne InItem
    brl Nothing

    ;; In a line to edit, LineEdit selects.
    InItem:
    lda ModalDialog::Part
    cmp #PART_EDIT_LINE
    bne CheckText
    pea 0
    tdc
    clc
    adc #ModalDialog::EventRecord
    pha
    ldy #ITEM_DESCRIPTION + 2
    lda [ModalDialog::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ModalDialog::ControlPointer],y
    pha
    ldx #TOOL_LE_CLICK
    jsl ToolDispatcher
    brl ModalItem

    ;; A text, an icon or what the program draws needs no more.
    CheckText:
    lda ModalDialog::Part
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

    ;; The item may end the dialog.
    TakeClick:
    brl ModalItem

    ;; Is it in a part of a scroll bar?
    CheckPart:
    lda ModalDialog::Part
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
    lda ModalDialog::EventRecord + 12
    pha
    lda ModalDialog::EventRecord + 10
    pha
    lda #$FFFF
    pha
    pha
    lda ModalDialog::ControlHandle + 2
    pha
    lda ModalDialog::ControlHandle
    pha
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    sta ModalDialog::Part
    beq Nothing
    brl ModalItem

    ;; A scroll bar scrolls while the button is down.
    TrackScroll:
    pha
    lda ModalDialog::EventRecord + 12
    pha
    lda ModalDialog::EventRecord + 10
    pha
    pea FIRMWARE_BANK >> 16
    pea ScrollItem
    lda ModalDialog::ControlHandle + 2
    pha
    lda ModalDialog::ControlHandle
    pha
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    sta ModalDialog::Part
    beq Nothing
    brl ModalItem

    ;; Beeps for a click outside.
    ClickOutside:
    pea 1
    ldy #PAGE_SOUND
    lda [ModalDialog::Page],y
    dey
    tax
    bne BeepOwn
    dey
    lda [ModalDialog::Page],y
    bne BeepOwn
    jsl FIRMWARE_BANK + Beep
    bra GoOn

    ;; Has the program's routine beep.
    BeepOwn:
    lda [ModalDialog::Page],y
    jsl FIRMWARE_BANK + CallPointer
    bra GoOn

    ;; There is no item.
    Nothing:
    stz ModalDialog::Result
    stz ModalDialog::Part

    ;; Goes on.
    GoOn:
    brl ModalGoOn
.endproc

;; Gives a key to the line to edit with the caret. Tab moves the caret to the next line.
.proc ModalKey
    ldy #DIALOG_EDITED
    lda [ModalDialog::Dialog],y
    bne HasLine
    brl Nothing

    ;; One has it.
    HasLine:
    tax
    pha
    pha
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcc CheckTab
    brl NoItem

    ;; Is the key Tab?
    CheckTab:
    pla
    sta ModalDialog::ControlHandle
    pla
    sta ModalDialog::ControlHandle + 2
    lda ModalDialog::EventRecord + 2
    and #$00FF
    cmp #KEY_TAB
    bne CheckCommand
    pha
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    lda ModalDialog::ControlHandle + 2
    pha
    lda ModalDialog::ControlHandle
    pha
    jsl FIRMWARE_BANK + FindNextLine
    plx
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    phx
    pea 0
    pea TEXT_END
    ldx #TOOL_SELECT_I_TEXT
    jsl ToolDispatcher
    brl Nothing

    ;; With Apple, only the arrows are for the line.
    CheckCommand:
    lda ModalDialog::EventRecord + 14
    and #MODIFIER_APPLE
    beq GiveKey
    lda ModalDialog::EventRecord + 2
    and #$00FF
    cmp #KEY_LEFT
    beq GiveKey
    cmp #KEY_RIGHT
    beq GiveKey
    brl ModalItem

    ;; Gives the key to LineEdit.
    GiveKey:
    lda [ModalDialog::ControlHandle]
    sta ModalDialog::ControlPointer
    ldy #2
    lda [ModalDialog::ControlHandle],y
    sta ModalDialog::ControlPointer + 2
    lda ModalDialog::EventRecord + 2
    and #$00FF
    pha
    lda ModalDialog::EventRecord + 14
    pha
    ldy #ITEM_DESCRIPTION + 2
    lda [ModalDialog::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ModalDialog::ControlPointer],y
    pha
    ldx #TOOL_LE_KEY
    jsl ToolDispatcher
    lda #PART_EDIT_LINE
    sta ModalDialog::Part
    brl ModalItem

    ;; There is no such item.
    NoItem:
    plx
    plx

    ;; There is no item.
    Nothing:
    stz ModalDialog::Result
    stz ModalDialog::Part
    brl ModalGoOn
.endproc

;; Draws the dialog.
.proc ModalUpdate
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    ldx #TOOL_BEGIN_UPDATE
    jsl ToolDispatcher
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    ldx #TOOL_DRAW_DIALOG
    jsl ToolDispatcher
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    ldx #TOOL_END_UPDATE
    jsl ToolDispatcher
    stz ModalDialog::Result
    stz ModalDialog::Part
    brl ModalGoOn
.endproc

;; Has the line to edit show or hide its caret, as the dialog comes to the front or leaves it.
.proc ModalActivate
    ldy #DIALOG_EDITED
    lda [ModalDialog::Dialog],y
    beq Nothing
    tax
    pha
    pha
    lda ModalDialog::Dialog + 2
    pha
    lda ModalDialog::Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NoItem
    pla
    sta ModalDialog::ControlHandle
    pla
    sta ModalDialog::ControlHandle + 2
    lda [ModalDialog::ControlHandle]
    sta ModalDialog::ControlPointer
    ldy #2
    lda [ModalDialog::ControlHandle],y
    sta ModalDialog::ControlPointer + 2
    ldy #ITEM_DESCRIPTION + 2
    lda [ModalDialog::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ModalDialog::ControlPointer],y
    pha
    lda ModalDialog::EventRecord + 14
    and #MODIFIER_ACTIVE
    bne Activate
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher
    bra Nothing

    ;; The dialog comes to the front.
    Activate:
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher

    ;; There is no item.
    Nothing:
    stz ModalDialog::Result
    stz ModalDialog::Part
    brl ModalGoOn

    ;; There is no such item.
    NoItem:
    plx
    plx
    bra Nothing
.endproc

;; Ends the dialog with an item, unless it is disabled.
.proc ModalItem
    lda [ModalDialog::ControlHandle]
    sta ModalDialog::ControlPointer
    ldy #2
    lda [ModalDialog::ControlHandle],y
    sta ModalDialog::ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ModalDialog::ControlPointer],y
    and #ITEM_DISABLED
    bne Disabled
    ldy #ITEM_NUMBER
    lda [ModalDialog::ControlPointer],y
    sta ModalDialog::Result
    bra GoOn

    ;; It is disabled.
    Disabled:
    stz ModalDialog::Result
    stz ModalDialog::Part

    ;; Goes on.
    GoOn:
    brl ModalGoOn
.endproc

;; Checks whether a window is a dialog of a kind. A dialog is known by the size of its record's block. The parameters
;; are on the stack.
;; Out: A = 0 for such a dialog and 1 otherwise, carry = set for another window
.proc CheckKind
    ;; The kind.
    Kind = $07

    ;; The pointer to the dialog.
    Dialog = $09

    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    lda Dialog
    ldy Dialog + 2
    jsr FindRecord
    cmp #0
    bne CheckSize
    cpy #0
    bne CheckSize
    lda #1
    bra End

    ;; The window has a block of its own: how large is it?
    CheckSize:
    pha
    pha
    phy
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    ply
    cmp #DIALOG_RECORD_BYTES
    bne NotDialog
    cpy #0
    beq CompareKind

    ;; It is another window.
    NotDialog:
    lda #1
    bra End

    ;; It is a dialog. Is it of the kind?
    CompareKind:
    ldy #DIALOG_KIND
    lda [Dialog],y
    cmp Kind
    bne NotDialog
    lda #0

    ;; Takes the parameters away under the return address.
    End:
    pld
    tay
    lda 6,s
    sta 12,s
    lda 5,s
    sta 11,s
    tsc
    clc
    adc #4 + 6
    tcs
    tya
    cmp #1
    rtl
.endproc

;; Has the caret of a dialog blink. The parameter is on the stack.
;; Out: A = the error or 0, carry = set for an error
.proc BlinkCaret
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the dialog.
    Dialog = $0B

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    ldy #DIALOG_EDITED
    lda [Dialog],y
    beq End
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
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    pha
    ldx #TOOL_LE_IDLE
    jsl ToolDispatcher

    ;; Takes the parameter away under the return address.
    End:
    pld
    tay
    lda 10,s
    sta 14,s
    lda 9,s
    sta 13,s
    tsc
    clc
    adc #8 + 4
    tcs
    tya
    cmp #1
    rtl

    ;; There is no such item.
    NoItem:
    plx
    plx
    bra End
.endproc

;; The default filter: Return clicks the button that it is for, and Apple with X, C and V cuts, copies and pastes. The
;; parameters are on the stack, with room for the result.
;; A and the carry have no meaning.
.proc FilterEvent
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the place for the item's number.
    ItemPointer = $0B

    ;; The pointer to the event's record.
    EventRecord = $0F

    ;; The pointer to the dialog.
    Dialog = $13

    ;; Not 0 if the filter has given an item.
    Result = $17

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    stz Result
    ldy #EVENT_KIND
    lda [EventRecord],y
    cmp #EVENT_KEY
    beq CheckApple
    cmp #EVENT_KEY_AGAIN
    beq CheckApple
    brl End

    ;; It is a key. Is Apple down?
    CheckApple:
    ldy #EVENT_MODIFIERS
    lda [EventRecord],y
    and #MODIFIER_APPLE
    beq CheckReturn
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    and #$00FF
    ora #$20
    cmp #'x'
    bne CheckCopy
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_DLG_CUT
    jsl ToolDispatcher
    brl End

    ;; Is it C?
    CheckCopy:
    cmp #'c'
    bne CheckPaste
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_DLG_COPY
    jsl ToolDispatcher
    brl End

    ;; Is it V?
    CheckPaste:
    cmp #'v'
    bne CheckReturn
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_DLG_PASTE
    jsl ToolDispatcher
    brl End

    ;; Is the key Return?
    CheckReturn:
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    and #$00FF
    cmp #KEY_RETURN
    beq ClickButton
    brl End

    ;; Finds the button that it is for.
    ClickButton:
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldy #DIALOG_DEFAULT_BUTTON
    lda [Dialog],y
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcc HasButton
    brl NoButton

    ;; Is it a button?
    HasButton:
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_BUTTON
    beq CheckState
    brl End

    ;; Is it visible and active? Then it shows as clicked for a moment, and ends the dialog unless it is disabled.
    CheckState:
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    tax
    and #CONTROL_INVISIBLE
    bne End
    txa
    and #$FF00
    xba
    cmp #HIGHLIGHT_INACTIVE
    beq End
    pea PART_HIGHLIGHT_BUTTON
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    pea 0
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #ITEM_DISABLED
    bne End
    ldy #DIALOG_DEFAULT_BUTTON
    lda [Dialog],y
    sta [ItemPointer]
    lda #1
    sta Result

    ;; Takes the parameters away under the return address.
    End:
    pld
    tay
    lda 10,s
    sta 22,s
    lda 9,s
    sta 21,s
    tsc
    clc
    adc #8 + 12
    tcs
    tya
    cmp #1
    rtl

    ;; There is no such item.
    NoButton:
    plx
    plx
    bra End
.endproc

;; Beeps. The number of times is on the stack.
;; Out: A = 0, carry = clear
.proc Beep
    ;; The number of times.
    Count = $03

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd

    ;; Beeps once more.
    Next:
    dec Count
    bmi End
    ldx #TOOL_SYS_BEEP
    jsl ToolDispatcher
    bra Next

    ;; Takes the parameter away under the return address.
    End:
    lda #0
    pld
    tay
    lda 2,s
    sta 4,s
    lda 1,s
    sta 3,s
    tsc
    clc
    adc #2
    tcs
    tya
    cmp #1
    rtl
.endproc

;; Finds the next line to edit after an item's, or the first one after the last. The parameters are on the stack, with
;; room for the result.
;; Out: A = 0, carry = clear
.proc FindNextLine
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The handle of the item's control.
    ControlHandle = $07

    ;; The pointer to the dialog.
    Dialog = $0B

    ;; The number of the item.
    Result = $0F

    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd

    ;; Goes on with the control after this one.
    Next:
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_NEXT
    lda [ControlPointer],y
    sta ControlHandle
    ldy #2
    lda [ControlPointer],y
    sta ControlHandle + 2
    lda ControlHandle
    bne Check
    lda ControlHandle + 2
    beq Wrap

    ;; Is it a line to edit?
    Check:
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_EDIT_LINE
    bne Next
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    sta Result
    lda #0
    pld
    tay
    lda 6,s
    sta 14,s
    lda 5,s
    sta 13,s
    tsc
    clc
    adc #4 + 8
    tcs
    tya
    cmp #1
    rtl

    ;; There are no more: starts with the dialog's first control.
    Wrap:
    ldy #DIALOG_CONTROLS
    lda [Dialog],y
    sta ControlHandle
    ldy #DIALOG_CONTROLS + 2
    lda [Dialog],y
    sta ControlHandle + 2
    bra Check
.endproc

;; DefaultFilter: runs the default filter for an event.
;; Out: A = 0, carry = clear
.proc DefaultFilter
    ;; The pointer to the place for the item's number.
    ItemPointer = $06

    ;; The pointer to the event's record.
    EventPointer = $0A

    ;; The pointer to the dialog.
    Dialog = $0E

    ;; Not 0 if the filter has given an item.
    Result = $12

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
    lda EventPointer + 2
    pha
    lda EventPointer
    pha
    lda ItemPointer + 2
    pha
    lda ItemPointer
    pha
    jsl FIRMWARE_BANK + FilterEvent
    pla
    sta Result
    lda #0
    pld
    tay
    lda 5,s
    sta 17,s
    lda 3,s
    sta 15,s
    lda 1,s
    sta 13,s
    tsc
    clc
    adc #12
    tcs
    tya
    cmp #1
    rtl
.endproc
