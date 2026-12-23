; retrocore: style=strict
;; The calls for the texts of a dialog.

;; GetIText: copies the text of an item, with its length before it, to the program's string.
;; Out: A = the error or 0, carry = set for an error
.proc GetIText
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The pointer to a text that the user can't edit.
    TextPointer = $08

    ;; The handle of the edit record.
    EditHandle = $0C

    ;; The pointer to it.
    Edit = $10

    ;; The handle of its text.
    TextHandle = $14

    ;; The pointer to it.
    EditedText = $18

    ;; The pointer to the program's string.
    String = $22

    ;; The item's number.
    Number = $26

    ;; The pointer to the dialog.
    Dialog = $28

    tsc
    sec
    sbc #28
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
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_EDIT_LINE
    beq GetEdited
    cmp #ITEM_STATIC_TEXT
    beq GetStatic
    lda #0
    sta [String]
    lda #ERROR_ITEM_TYPE
    brl End

    ;; It is a text that the user can't edit, with its length before it.
    GetStatic:
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    sta TextPointer
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    sta TextPointer + 2
    lda [TextPointer]
    beq StoreStatic
    and #$00FF
    tay
    sep #%00100000

    ;; Copies a character.
    CopyStatic:
    .a8
    lda [TextPointer],y
    sta [String],y
    dey
    bpl CopyStatic

    ;; Stores the length.
    StoreStatic:
    lda [TextPointer]
    sta [String]
    rep #%00100000

    ;; Ends without an error.
    EndStatic:
    .a16
    brl EndWell

    ;; It is a line to edit.
    GetEdited:
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    sta EditHandle
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    sta EditHandle + 2
    lda [EditHandle]
    sta Edit
    ldy #2
    lda [EditHandle],y
    sta Edit + 2
    lda [Edit]
    sta TextHandle
    ldy #EDIT_TEXT + 2
    lda [Edit],y
    sta TextHandle + 2
    lda [TextHandle]
    sta EditedText
    ldy #2
    lda [TextHandle],y
    sta EditedText + 2
    ldy #EDIT_LENGTH
    lda [Edit],y
    sep #%00100000

    ;; Has it characters?
    CheckLength:
    .a8
    beq StoreLength
    tay
    tax
    dey

    ;; Copies a character, one byte on to make room for the length.
    CopyEdited:
    lda [EditedText],y
    iny
    sta [String],y
    dey
    dey
    bpl CopyEdited
    txa

    ;; Stores the length.
    StoreLength:
    sta [String]
    rep #%00100000

    ;; Ends without an error.
    EndWell:
    .a16
    lda #0

    ;; Ends the call.
    End:
    ldx #28
    jmp EndWithFiveWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; SetIText: changes the text of an item, and draws it. A text that the user can't edit stays the program's, and must
;; not go away.
;; Out: A = the error or 0, carry = set for an error
.proc SetIText
    ;; The handle of the item's control.
    ControlHandle = $00

    ;; The pointer to its record.
    ControlPointer = $04

    ;; The handle of the edit record.
    EditHandle = $08

    ;; The pointer to the text after its length.
    Characters = $0C

    ;; The pointer to the program's string.
    String = $16

    ;; The item's number.
    Number = $1A

    ;; The pointer to the dialog.
    Dialog = $1C

    tsc
    sec
    sbc #16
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
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_EDIT_LINE
    beq SetEdited
    cmp #ITEM_STATIC_TEXT
    beq SetStatic
    lda #ERROR_ITEM_TYPE
    brl End

    ;; It is a text that the user can't edit: the control gets the pointer.
    SetStatic:
    lda String + 2
    pha
    lda String
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SET_CTL_TITLE
    jsl ToolDispatcher
    brl End

    ;; It is a line to edit: LineEdit copies the text. Setting the title to the same handle draws the control.
    SetEdited:
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    sta EditHandle
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    sta EditHandle + 2
    lda String
    clc
    adc #1
    sta Characters
    lda String + 2
    adc #0
    sta Characters + 2
    lda Characters + 2
    pha
    lda Characters
    pha
    lda [String]
    and #$00FF
    pha
    lda EditHandle + 2
    pha
    lda EditHandle
    pha
    ldx #TOOL_LE_SET_TEXT
    jsl ToolDispatcher
    bcs End
    lda EditHandle + 2
    pha
    lda EditHandle
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SET_CTL_TITLE
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldx #16
    jmp EndWithFiveWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; SelectIText: has a line to edit get the caret or a selection.
;; Out: A = the error or 0, carry = set for an error
.proc SelectIText
    ;; The handle of the control that had the caret.
    FormerHandle = $00

    ;; The handle of the item's control.
    ControlHandle = $04

    ;; The pointer to its record.
    ControlPointer = $08

    ;; The handle of the edit record.
    EditHandle = $0C

    ;; The end of the selection.
    SelectionEnd = $16

    ;; Its start.
    SelectionStart = $18

    ;; The item's number.
    Number = $1A

    ;; The pointer to the dialog.
    Dialog = $1C

    tsc
    sec
    sbc #16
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
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_TYPE
    lda [ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_EDIT_LINE
    beq Select
    lda #ERROR_ITEM_TYPE
    brl End

    ;; It is a line to edit: selects in its text.
    Select:
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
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
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    sta EditHandle
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    sta EditHandle + 2
    lda SelectionStart
    pha
    lda SelectionEnd
    pha
    lda EditHandle + 2
    pha
    lda EditHandle
    pha
    ldx #TOOL_LE_SET_SELECT
    jsl ToolDispatcher
    ldy #DIALOG_EDITED
    lda [Dialog],y
    cmp Number
    bne Deactivate
    brl Restore

    ;; Another line had the caret: it loses it.
    Deactivate:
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
    bcs NoFormer
    pla
    sta FormerHandle
    pla
    sta FormerHandle + 2
    lda [FormerHandle]
    sta ControlPointer
    ldy #2
    lda [FormerHandle],y
    sta ControlPointer + 2
    ldy #ITEM_DESCRIPTION + 2
    lda [ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [ControlPointer],y
    pha
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher
    bra Activate

    ;; There was none.
    NoFormer:
    plx
    plx

    ;; Is the dialog in front? Then the line is active.
    Activate:
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    cmp Dialog
    bne Keep
    cpx Dialog + 2
    bne Keep
    lda EditHandle + 2
    pha
    lda EditHandle
    pha
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher

    ;; Stores its number.
    Keep:
    lda Number
    ldy #DIALOG_EDITED
    sta [Dialog],y

    ;; Sets the program's port again, which has been on the stack.
    Restore:
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda #0

    ;; Ends the call.
    End:
    ldx #16
    jmp EndWithFiveWords

    ;; The item isn't there.
    NotFound:
    plx
    plx
    bra End
.endproc

;; ParamText: stores the pointers to four strings that go into the texts of dialogs, in place of ^0 to ^3. A pointer
;; of 0 leaves the former one.
;; In: A = the direct page
;; Out: A = 0, carry = clear
.proc ParamText
    ;; The pointer to the tool set's direct page.
    Page = $00

    ;; The pointers, the last one first.
    Strings = $0A

    tay
    tsc
    sec
    sbc #4
    tcs
    phd
    inc a
    tcd
    sty Page
    stz Page + 2
    ldx #12
    ldy #PAGE_TEXTS

    ;; Is there a string?
    Next:
    lda Strings,x
    bne Store
    lda Strings + 2,x
    beq Skip

    ;; Stores its pointer.
    Store:
    lda Strings,x
    sta [Page],y
    iny
    iny
    lda Strings + 2,x
    sta [Page],y
    iny
    iny
    bra Count

    ;; Leaves the former one.
    Skip:
    iny
    iny
    iny
    iny

    ;; Goes on with the next string.
    Count:
    dex
    dex
    dex
    dex
    bpl Next
    lda #0
    pld
    tay
    lda 9,s
    sta 25,s
    lda 7,s
    sta 23,s
    lda 5,s
    sta 21,s
    tsc
    clc
    adc #4 + 16
    tcs
    tya
    cmp #1
    rtl
.endproc
