; retrocore: style=strict
;; The calls for the items of a dialog.

;; The definition procedures of the items' controls, by the type from <ITEM_BUTTON> on. Those of the Control Manager
;; have a number in the high byte.
ItemProcedures:
    .dword $00000000, $02000000, $04000000, $06000000, 0
    .dword FIRMWARE_BANK + TextDefinition, FIRMWARE_BANK + LongTextDefinition
    .dword FIRMWARE_BANK + EditLineDefinition, FIRMWARE_BANK + IconDefinition
    .dword FIRMWARE_BANK + PictureDefinition, FIRMWARE_BANK + UserItemDefinition
    .dword 0, FIRMWARE_BANK + LongTextDefinition

;; NewDItem: adds an item to a dialog, which is a control with the item's number and type as its reference value.
;; Out: A = the error or 0, carry = set for an error
.proc NewDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's type without bit 15.
    PlainType = $08

    ;; The control's definition procedure.
    Procedure = $0A

    ;; The pointer to the program's port.
    KeptPort = $0E

    ;; The program's action procedure for a scroll bar, or 0.
    ScrollAction = $12

    ;; The control's second parameter.
    Parameter2 = $16

    ;; The control's first parameter.
    Parameter1 = $18

    ;; The pointer to the title of a control of the program's.
    UserTitle = $1A

    ;; The pointer to the color table, or 0.
    Colors = $24

    ;; The item's flags.
    Flags = $28

    ;; The item's value.
    Value = $2A

    ;; The item's text, or whatever its type needs.
    Description = $2C

    ;; The item's type.
    Type = $30

    ;; The pointer to the item's rectangle.
    Rectangle = $32

    ;; The item's number.
    Number = $36

    ;; The pointer to the dialog.
    Dialog = $38

    tsc
    sec
    sbc #30
    tcs
    phd
    inc a
    tcd
    stz Parameter2
    stz Parameter1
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
    lda Type
    and #$FFFF - ITEM_DISABLED
    sta PlainType
    cmp #ITEM_BUTTON
    bcs CheckEnd
    brl NoSuchType

    ;; Is there such a type?
    CheckEnd:
    cmp #ITEM_TYPES_END
    bcc CheckUser
    brl NoSuchType

    ;; Is it a control of the program's? Then the description is the definition procedure, and the title is a space.
    CheckUser:
    cmp #ITEM_USER_CONTROL
    bne CheckUser2
    lda Description
    sta Procedure
    lda Description + 2
    sta Procedure + 2
    lda #EmptyTitle & $FFFF
    sta Description
    lda #FIRMWARE_BANK >> 16
    sta Description + 2
    bra Make

    ;; Is it one with a title and parameters?
    CheckUser2:
    cmp #ITEM_USER_CONTROL_2
    bne CheckScroll
    ldy #USER_CONTROL_PROCEDURE
    lda [Description],y
    sta Procedure
    ldy #USER_CONTROL_PROCEDURE + 2
    lda [Description],y
    sta Procedure + 2
    ldy #USER_CONTROL_PARAMETER_2
    lda [Description],y
    sta Parameter2
    ldy #USER_CONTROL_PARAMETER_1
    lda [Description],y
    sta Parameter1
    ldy #USER_CONTROL_TITLE
    lda [Description],y
    sta UserTitle
    ldy #USER_CONTROL_TITLE + 2
    lda [Description],y
    sta UserTitle + 2
    lda UserTitle
    sta Description
    lda UserTitle + 2
    sta Description + 2
    bra Make

    ;; Is it a scroll bar? Then the description is the action procedure, and the title is a space.
    CheckScroll:
    cmp #ITEM_SCROLL_BAR
    bne CheckButton
    lda Description
    sta ScrollAction
    lda Description + 2
    sta ScrollAction + 2
    lda #EmptyTitle & $FFFF
    sta Description
    lda #FIRMWARE_BANK >> 16
    sta Description + 2
    bra GetProcedure

    ;; The button that Return is for gets a bold frame.
    CheckButton:
    cmp #ITEM_BUTTON
    bne GetProcedure
    ldy #DIALOG_DEFAULT_BUTTON
    lda [Dialog],y
    cmp Number
    bne GetProcedure
    lda Flags
    ora #1
    sta Flags

    ;; Has the type a definition procedure of the tool set's or the Control Manager's?
    GetProcedure:
    lda PlainType
    sec
    sbc #ITEM_BUTTON
    asl a
    asl a
    tax
    lda FIRMWARE_BANK + ItemProcedures,x
    sta Procedure
    lda FIRMWARE_BANK + ItemProcedures + 2,x
    sta Procedure + 2

    ;; Makes the control: the first parameters.
    Make:
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Rectangle + 2
    pha
    lda Rectangle
    pha
    lda Description + 2
    pha
    lda Description
    pha
    lda Flags
    pha
    lda PlainType
    cmp #ITEM_SCROLL_BAR
    beq AskScroll
    lda Value
    pha
    lda Parameter1
    pha
    lda Parameter2
    pha
    brl MakeControl

    ;; Asks the action procedure for the value, the size of what shows and the size of the data.
    AskScroll:
    lda ScrollAction
    bne HasAction
    lda ScrollAction + 2
    beq NoAction

    ;; There may be one: bit 31 of its address must be 0.
    HasAction:
    lda ScrollAction + 2
    bmi NoAction
    pha
    pea SCROLL_GET_VALUE
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    lda ScrollAction
    ldx ScrollAction + 1
    jsl FIRMWARE_BANK + CallPointer
    pha
    pea SCROLL_GET_VIEW
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    lda ScrollAction
    ldx ScrollAction + 1
    jsl FIRMWARE_BANK + CallPointer
    pha
    pea SCROLL_GET_DATA
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    lda ScrollAction
    ldx ScrollAction + 1
    jsl FIRMWARE_BANK + CallPointer
    bra MakeControl

    ;; There is none: takes the usual sizes.
    NoAction:
    lda Value
    pha
    pea DEFAULT_VIEW_SIZE
    pea DEFAULT_DATA_SIZE

    ;; The other parameters.
    MakeControl:
    lda Procedure + 2
    pha
    lda Procedure
    pha
    lda Type
    pha
    lda Number
    pha
    lda Colors + 2
    pha
    lda Colors
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda #0
    ldx ControlHandle
    bne Extend
    ldx ControlHandle + 2
    bne Extend

    ;; There is no such type, or the control couldn't be made.
    NoSuchType:
    lda #ERROR_NEW_ITEM
    bra End

    ;; The control of a scroll bar gets room for the action procedure.
    Extend:
    ldx PlainType
    cpx #ITEM_SCROLL_BAR
    bne End
    pea 0
    pea SCROLL_CONTROL_BYTES
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Undo
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    lda ScrollAction
    ldy #ITEM_SCROLL_ACTION
    sta [ControlPointer],y
    lda ScrollAction + 2
    iny
    iny
    sta [ControlPointer],y
    lda #0
    bra End

    ;; There is no room: disposes of the control.
    Undo:
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_DISPOSE_CONTROL
    jsl ToolDispatcher
    pla

    ;; Sets the program's port again, and takes the parameters away under the two return addresses.
    End:
    pha
    lda KeptPort + 2
    pha
    lda KeptPort
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pla
    pld
    tay
    lda 35,s
    sta 59,s
    lda 33,s
    sta 57,s
    lda 31,s
    sta 55,s
    tsc
    clc
    adc #30 + 24
    tcs
    tya
    cmp #1
    rtl
.endproc

;; The title of a control without one: a space.
EmptyTitle:
    .byte 1, " "

;; Makes a control of the program's an item of its dialog, by storing a number and <ITEM_USER_CONTROL> in its
;; reference value. The documents don't have this call.
;; Out: A = 0, carry = clear
.proc AdoptControl
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The item's number.
    Number = $0A

    ;; The handle of the item's control.
    ControlHandle = $0C

    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    lda #ITEM_USER_CONTROL
    ldy #ITEM_TYPE
    sta [ControlPointer],y
    lda Number
    ldy #ITEM_NUMBER
    sta [ControlPointer],y
    lda #0
    ldx #4
    jmp EndWithThreeWords
.endproc

;; RemoveDItem: takes an item away. If it is the text to edit, the next one gets the caret.
;; Out: A = the error or 0, carry = set for an error
.proc RemoveDItem
    ;; The pointer to the program's port.
    KeptPort = $00

    ;; The handle of the item's control.
    ControlHandle = $04

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcc Found
    brl NotFound

    ;; The item is there.
    Found:
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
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
    ldy #DIALOG_EDITED
    lda [Dialog],y
    cmp Number
    bne Dispose
    lda #0
    sta [Dialog],y
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsl FIRMWARE_BANK + FindNextLine
    plx
    cpx Number
    beq Dispose
    lda Dialog + 2
    pha
    lda Dialog
    pha
    phx

    ; Selects all of its text.
    pea 0
    pea TEXT_END
    ldx #TOOL_SELECT_I_TEXT
    jsl ToolDispatcher

    ;; Disposes of its control.
    Dispose:
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_DISPOSE_CONTROL
    jsl ToolDispatcher
    pha
    lda KeptPort + 2
    pha
    lda KeptPort
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pla

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; GetNewDItem: adds an item to a dialog from a template.
;; Out: A = the error or 0, carry = set for an error
.proc GetNewDItem
    ;; The pointer to the template.
    Template = $06

    ;; The pointer to the dialog.
    Dialog = $0A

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
    ldy #ITEM_TEMPLATE_NUMBER
    lda [Template],y
    pha
    lda Template
    clc
    adc #ITEM_TEMPLATE_RECTANGLE
    tax
    lda Template + 2
    adc #0
    pha
    phx
    ldy #ITEM_TEMPLATE_TYPE
    lda [Template],y
    pha
    ldy #ITEM_TEMPLATE_DESCRIPTION + 2
    lda [Template],y
    pha
    ldy #ITEM_TEMPLATE_DESCRIPTION
    lda [Template],y
    pha
    ldy #ITEM_TEMPLATE_VALUE
    lda [Template],y
    pha
    iny
    iny
    lda [Template],y
    pha
    ldy #ITEM_TEMPLATE_COLORS + 2
    lda [Template],y
    pha
    ldy #ITEM_TEMPLATE_COLORS
    lda [Template],y
    pha
    ldx #TOOL_NEW_D_ITEM
    jsl ToolDispatcher
    ldx #0
    jmp EndWithFourWords
.endproc

;; GetControlDItem: puts the handle of an item's control in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetControlDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's number.
    Number = $10

    ;; The pointer to the dialog.
    Dialog = $12

    ;; The handle, or 0.
    Result = $16

    tsc
    sec
    sbc #10
    tcs
    phd
    inc a
    tcd
    stz Result
    stz Result + 2
    ldy #DIALOG_CONTROLS
    lda [Dialog],y
    sta ControlHandle
    ldy #DIALOG_CONTROLS + 2
    lda [Dialog],y
    sta ControlHandle + 2

    ;; Is there one more control?
    Next:
    lda ControlHandle
    bne Compare
    lda ControlHandle + 2
    bne Compare
    lda #ERROR_NO_ITEM
    bra End

    ;; Is it this item's?
    Compare:
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    cmp Number
    beq Found
    lda [ControlPointer]
    sta ControlHandle
    ldy #2
    lda [ControlPointer],y
    sta ControlHandle + 2
    bra Next

    ;; It is.
    Found:
    lda ControlHandle
    sta Result
    lda ControlHandle + 2
    sta Result + 2
    lda #0

    ;; Ends the call.
    End:
    ldx #10
    jmp EndWithThreeWords
.endproc

;; Puts a word of an item's control in the caller's result, and ends the call.
;; In: Y = the place of the word
;; Out: A = the error or 0, carry = set for an error
.proc GetItemWord
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    ;; The caller's result.
    Result = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    phy
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ply
    lda [ControlPointer],y
    sta Result
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc

;; Stores the caller's word in an item's control, and ends the call.
;; In: Y = the place of the word
;; Out: A = the error or 0, carry = set for an error
.proc SetItemWord
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    ;; The word.
    Value = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    phy
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ply
    lda Value
    sta [ControlPointer],y
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithFourWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc

;; GetDItemType: puts the type of an item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetDItemType
    ldy #ITEM_TYPE
    jmp GetItemWord
.endproc

;; SetDItemType: changes the type of an item, but not its control.
;; Out: A = the error or 0, carry = set for an error
.proc SetDItemType
    ldy #ITEM_TYPE
    jmp SetItemWord
.endproc

;; GetDItemBox: puts an item's rectangle in the program's.
;; Out: A = the error or 0, carry = set for an error
.proc GetDItemBox
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the program's rectangle.
    Box = $0E

    ;; The item's number.
    Number = $12

    ;; The pointer to the dialog.
    Dialog = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta [Box]
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    ldy #RECTANGLE_LEFT
    sta [Box],y
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    ldy #RECTANGLE_BOTTOM
    sta [Box],y
    ldy #CONTROL_RECTANGLE + 6
    lda [ControlPointer],y
    ldy #RECTANGLE_RIGHT
    sta [Box],y
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithFiveWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; SetDItemBox: changes an item's rectangle, and draws the item there.
;; Out: A = the error or 0, carry = set for an error
.proc SetDItemBox
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the new rectangle.
    Box = $0E

    ;; The item's number.
    Number = $12

    ;; The pointer to the dialog.
    Dialog = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    lda [Box]
    ldy #CONTROL_RECTANGLE
    sta [ControlPointer],y
    ldy #RECTANGLE_LEFT
    lda [Box],y
    ldy #CONTROL_RECTANGLE + 2
    sta [ControlPointer],y
    ldy #RECTANGLE_BOTTOM
    lda [Box],y
    ldy #CONTROL_RECTANGLE + 4
    sta [ControlPointer],y
    ldy #RECTANGLE_RIGHT
    lda [Box],y
    ldy #CONTROL_RECTANGLE + 6
    sta [ControlPointer],y
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SHOW_CONTROL
    jsl ToolDispatcher
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithFiveWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; GetFirstDItem: puts the number of a dialog's first item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetFirstDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to the dialog.
    Dialog = $0E

    ;; The number, or 0.
    Result = $12

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    ldy #DIALOG_CONTROLS
    lda [Dialog],y
    sta ControlHandle
    ldy #DIALOG_CONTROLS + 2
    lda [Dialog],y
    sta ControlHandle + 2
    lda ControlHandle
    bne HasItem
    lda ControlHandle + 2
    bne HasItem
    stz Result
    lda #ERROR_NO_ITEM
    bra End

    ;; There is one.
    HasItem:
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    sta Result
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithTwoWords
.endproc

;; GetNextDItem: puts the number of the item after another in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetNextDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    ;; The number, or 0 after the last item.
    Result = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    lda [ControlPointer]
    sta ControlHandle
    ldy #2
    lda [ControlPointer],y
    sta ControlHandle + 2

    ; The bytes 1 and 2 of a handle are enough to tell it from 0.
    lda ControlHandle + 1
    bne HasNext
    sta Result
    bra EndWell

    ;; There is one.
    HasNext:
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    sta Result

    ;; Ends without an error.
    EndWell:
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    stz Result
    plx
    plx
    bra End
.endproc

;; GetDItemValue: puts the value of an item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetDItemValue
    ;; The item's number.
    Number = $06

    ;; The pointer to the dialog.
    Dialog = $08

    ;; The caller's result.
    Result = $0C

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    pha
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha

    ; The handle stays on the stack for the next call.
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    pla
    sta Result
    lda #0

    ;; Ends the call.
    End:
    ldx #0
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc

;; SetDItemValue: changes the value of an item.
;; Out: A = the error or 0, carry = set for an error
.proc SetDItemValue
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    ;; The new value.
    Value = $14

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    lda Value
    pha
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    lda 1,s
    sta ControlHandle
    lda 3,s
    sta ControlHandle + 2
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithFourWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc

;; GetDefButton: puts the number of the button that Return is for in the caller's result.
;; Out: A = 0, carry = clear
.proc GetDefButton
    ;; The pointer to the dialog.
    Dialog = $06

    ;; The caller's result.
    Result = $0A

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    ldy #DIALOG_DEFAULT_BUTTON
    lda [Dialog],y
    sta Result
    lda #0
    ldx #0
    jmp EndWithTwoWords
.endproc

;; SetDefButton: has Return be for another button, and changes the frames of both.
;; Out: A = the error or 0, carry = set for an error
.proc SetDefButton
    ;; The handle of the former button's control, or 0.
    FormerHandle = $00

    ;; The handle of the item's control.
    ControlHandle = $04

    ;; The pointer to its record.
    ControlPointer = $08

    ;; The pointer to the dialog.
    Dialog = $12

    ;; The number of the button.
    Number = $16

    tsc
    sec
    sbc #12
    tcs
    phd
    inc a
    tcd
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
    pla
    sta FormerHandle
    pla
    sta FormerHandle + 2
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcc Found
    brl NotFound

    ;; The new button is there. Is the former one?
    Found:
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    lda FormerHandle
    bne Restore
    lda FormerHandle + 2
    beq Set

    ;; Has it draw itself without the bold frame.
    Restore:
    lda [FormerHandle]
    sta ControlPointer
    ldy #2
    lda [FormerHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$FFFE
    sta [ControlPointer],y
    lda FormerHandle + 2
    pha
    lda FormerHandle
    pha
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher
    lda FormerHandle + 2
    pha
    lda FormerHandle
    pha
    ldx #TOOL_SHOW_CONTROL
    jsl ToolDispatcher

    ;; Has the button get the bold frame. Setting its title draws it.
    Set:
    lda Number
    ldy #DIALOG_DEFAULT_BUTTON
    sta [Dialog],y
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    ora #1
    sta [ControlPointer],y
    pha
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SET_CTL_TITLE
    jsl ToolDispatcher
    lda #0

    ;; Ends the call.
    End:
    ldx #12
    jmp EndWithThreeWords

    ;; The button isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; HideDItem: hides an item.
;; Out: A = the error or 0, carry = set for an error
.proc HideDItem
    ldx #0
    bra ShowDItem::Change
.endproc

;; ShowDItem: shows an item.
;; Out: A = the error or 0, carry = set for an error
.proc ShowDItem
    ;; Not 0 to show the item.
    Show = $05

    ;; The item's number.
    Number = $06

    ;; The pointer to the dialog.
    Dialog = $08

    ldx #1

    ;; X has 1 to show it, and 0 to hide it.
    Change:
    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    phx
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
    lda Show,s
    beq Hide
    ldx #TOOL_SHOW_CONTROL
    jsl ToolDispatcher
    bra Drop

    ;; Hides it.
    Hide:
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher

    ;; Takes X from the stack.
    Drop:
    plx

    ;; Ends the call.
    End:
    ldx #0
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc

;; FindDItem: puts the number of the item at a point in the caller's result.
;; Out: A = 0, carry = clear
.proc FindDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The point.
    Place = $0E

    ;; The pointer to the dialog.
    Dialog = $12

    ;; The number, or 0.
    Result = $16

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    stz Result
    pha
    pea 0
    tdc
    clc
    adc #ControlHandle
    pha
    lda Place + 2
    pha
    lda Place
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    beq End
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    sta Result

    ;; Ends the call.
    End:
    lda #0
    ldx #8
    jmp EndWithFourWords
.endproc

;; DisableDItem: has a click in an item not end the dialog.
;; Out: A = the error or 0, carry = set for an error
.proc DisableDItem
    ldx #0
    bra EnableDItem::Change
.endproc

;; EnableDItem: has a click in an item end the dialog.
;; Out: A = the error or 0, carry = set for an error
.proc EnableDItem
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The item's number.
    Number = $0E

    ;; The pointer to the dialog.
    Dialog = $10

    ldx #1

    ;; X has 1 to enable it, and 0 to disable it.
    Change:
    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    phx
    pha
    pha
    lda Dialog + 2
    pha
    lda Dialog
    pha
    lda Number
    pha
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    bcs NotFound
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
    plx
    beq Disable
    and #$FFFF - ITEM_DISABLED
    bra Store

    ;; Sets the bit.
    Disable:
    ora #ITEM_DISABLED

    ;; Stores the type.
    Store:
    sta [ControlPointer],y
    lda #0

    ;; Ends the call.
    End:
    ldx #8
    jmp EndWithThreeWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    plx
    bra End
.endproc
