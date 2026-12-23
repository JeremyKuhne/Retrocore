; retrocore: style=strict
;; The calls that make and close dialogs.

;; Makes a dialog's window, and has the dialog use the font of <SetDAFont>. The parameters are on the stack.
;; Out: A = the error or 0, carry = set for an error
.proc MakeDialog
    ;; The handle of the dialog's record.
    RecordHandle = $00

    ;; The pointer to it.
    Record = $04

    ;; The pointer to the dialog.
    Dialog = $08

    ;; The pointer to the tool set's direct page.
    Page = $0C

    ;; The handle of the block with the window's parameters.
    BlockHandle = $10

    ;; The pointer to them.
    Block = $14

    ;; The pointer to the rectangle of the window when it is zoomed.
    Zoom = $1B

    ;; The long word for the program.
    Reference = $1F

    ;; The bits for the window's frame.
    Frame = $23

    ;; The pointer to the window that is in front of it.
    Behind = $25

    ;; The pointer to the window's definition procedure, or 0.
    FrameProcedure = $29

    ;; The pointer to the title.
    Title = $2D

    ;; The pointer to the window's rectangle.
    Position = $31

    ;; The pointer to the place for the pointer to the dialog.
    ResultPointer = $35

    tsc
    sec
    sbc #24
    tcs
    phd
    inc a
    tcd
    pha
    ldx #TOOL_GET_CTL_D_PAGE
    jsl ToolDispatcher
    pla
    sta Page
    stz Page + 2
    ldy #PAGE_BLOCK
    lda [Page],y
    sta BlockHandle
    iny
    iny
    lda [Page],y
    sta BlockHandle + 2
    ldy #HANDLE_ATTRIBUTES
    lda [BlockHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [BlockHandle],y
    dey
    dey
    lda [BlockHandle],y
    sta Block + 2
    lda [BlockHandle]
    sta Block
    lda #0
    ldx #WINDOW_PARAMETERS_BYTES - 1
    ldy #0

    ;; Clears a word of the parameters.
    ClearParameter:
    sta [Block],y
    iny
    iny
    dex
    dex
    bpl ClearParameter
    lda #WINDOW_PARAMETERS_BYTES
    sta [Block]
    pha
    pha
    pea 0
    pea DIALOG_RECORD_BYTES
    ldy #PAGE_USER
    lda [Page],y
    pha
    pea $4010
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HasRecord
    brl Fail

    ;; The block for the record is there. It is fixed and doesn't cross a bank.
    HasRecord:
    pla
    sta RecordHandle
    pla
    sta RecordHandle + 2
    lda [RecordHandle]
    sta Record
    ldy #2
    lda [RecordHandle],y
    sta Record + 2
    lda #0
    ldx #DIALOG_RECORD_BYTES - 1
    ldy #0

    ;; Clears a word of the record.
    ClearRecord:
    sta [Record],y
    iny
    iny
    dex
    dex
    bpl ClearRecord
    lda Record
    ldy #WINDOW_STORAGE
    sta [Block],y
    lda Record + 2
    iny
    iny
    sta [Block],y
    lda [Position]
    ldy #WINDOW_POSITION
    sta [Block],y
    ldy #RECTANGLE_LEFT
    lda [Position],y
    ldy #WINDOW_POSITION + 2
    sta [Block],y
    ldy #RECTANGLE_BOTTOM
    lda [Position],y
    ldy #WINDOW_POSITION + 4
    sta [Block],y
    ldy #RECTANGLE_RIGHT
    lda [Position],y
    ldy #WINDOW_POSITION + 6
    sta [Block],y
    lda Title
    ldy #WINDOW_TITLE
    sta [Block],y
    lda Title + 2
    iny
    iny
    sta [Block],y
    lda Behind
    ldy #WINDOW_BEHIND
    sta [Block],y
    lda Behind + 2
    iny
    iny
    sta [Block],y
    lda Frame
    ora #WINDOW_RECORD_ALLOCATED
    ldy #WINDOW_FRAME
    sta [Block],y
    lda Reference
    ldy #WINDOW_REFERENCE
    sta [Block],y
    lda Reference + 2
    iny
    iny
    sta [Block],y
    lda [Zoom]
    ldy #WINDOW_ZOOM
    sta [Block],y
    ldy #RECTANGLE_LEFT
    lda [Zoom],y
    ldy #WINDOW_ZOOM + 2
    sta [Block],y
    ldy #RECTANGLE_BOTTOM
    lda [Zoom],y
    ldy #WINDOW_ZOOM + 4
    sta [Block],y
    ldy #RECTANGLE_RIGHT
    lda [Zoom],y
    ldy #WINDOW_ZOOM + 6
    sta [Block],y
    lda FrameProcedure
    ldy #WINDOW_FRAME_PROCEDURE
    sta [Block],y
    lda FrameProcedure + 2
    iny
    iny
    sta [Block],y
    pha
    pha
    lda Block + 2
    pha
    lda Block
    pha
    ldx #TOOL_NEW_WINDOW
    jsl ToolDispatcher
    bcc HasWindow
    brl Fail

    ;; The window is there. The dialog has no text to edit yet, and Return is for button 1.
    HasWindow:
    pla
    sta Dialog
    sta [ResultPointer]
    pla
    sta Dialog + 2
    ldy #2
    sta [ResultPointer],y
    lda #0
    ldy #DIALOG_EDITED
    sta [Dialog],y
    lda #1
    ldy #DIALOG_DEFAULT_BUTTON
    sta [Dialog],y
    ldy #PAGE_FONT
    lda [Page],y
    bne SetWindowFont
    iny
    lda [Page],y
    beq EndWell

    ;; Has the window's port use the font.
    SetWindowFont:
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
    ldy #PAGE_FONT + 2
    lda [Page],y
    pha
    dey
    dey
    lda [Page],y
    pha
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher

    ;; Ends without an error.
    EndWell:
    lda #0

    ;; Unlocks the block, and takes the parameters away under the return address.
    End:
    tax
    ldy #HANDLE_ATTRIBUTES
    lda [BlockHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [BlockHandle],y
    txa
    pld
    tay
    lda 26,s
    sta 56,s
    lda 25,s
    sta 55,s
    tsc
    clc
    adc #24 + 30
    tcs
    tya
    cmp #1
    rtl

    ;; Puts 0 in the caller's result, and ends with the error.
    Fail:
    tax
    pla
    pla
    lda #0
    sta [ResultPointer]
    ldy #2
    sta [ResultPointer],y
    txa
    bra End
.endproc

;; NewModalDialog: makes a modal dialog, whose window has an alert's frame and is in front.
;; Out: A = the error or 0, carry = set for an error
.proc NewModalDialog
    ;; The long word for the program.
    Reference = $06

    ;; Not 0 for a dialog that is visible at once.
    Visible = $0A

    ;; The pointer to the window's rectangle.
    Position = $0C

    ;; The pointer to the dialog.
    Result = $10

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    pea 0
    tdc
    clc
    adc #Result
    pha
    lda Position + 2
    pha
    lda Position
    pha

    ; No title, the usual procedure, and in front of all windows.
    lda #0
    pha
    pha
    pha
    pha
    dec a
    pha
    pha
    pea WINDOW_FRAME_ALERT
    lda Visible
    beq HasFrame
    pla
    ora #WINDOW_VISIBLE
    pha

    ;; The frame is right.
    HasFrame:
    lda Reference + 2
    pha
    lda Reference
    pha
    pea FIRMWARE_BANK >> 16
    pea NoRectangle
    jsl FIRMWARE_BANK + MakeDialog
    bcs End
    lda #KIND_MODAL
    ldy #DIALOG_KIND
    sta [Result],y
    lda #0

    ;; Takes the parameters away under the two return addresses.
    End:
    pld
    tay
    lda 5,s
    sta 15,s
    lda 3,s
    sta 13,s
    lda 1,s
    sta 11,s
    tsc
    clc
    adc #10
    tcs
    tya
    cmp #1
    rtl
.endproc

;; A rectangle of zeros, for a window that can't be zoomed.
NoRectangle:
    .word 0, 0, 0, 0

;; NewModelessDialog: makes a modeless dialog.
;; Out: A = the error or 0, carry = set for an error
.proc NewModelessDialog
    ;; The pointer to the rectangle of the window when it is zoomed.
    Zoom = $06

    ;; The long word for the program.
    Reference = $0A

    ;; The bits for the window's frame.
    Frame = $0E

    ;; The pointer to the window in front of it.
    Behind = $10

    ;; The pointer to the title.
    Title = $14

    ;; The pointer to the window's rectangle.
    Position = $18

    ;; The pointer to the dialog.
    Result = $1C

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    pea 0
    tdc
    clc
    adc #Result
    pha
    lda Position + 2
    pha
    lda Position
    pha
    lda Title + 2
    pha
    lda Title
    pha
    pea 0
    pea 0
    lda Behind + 2
    pha
    lda Behind
    pha
    lda Frame
    pha
    lda Reference + 2
    pha
    lda Reference
    pha
    lda Zoom + 2
    pha
    lda Zoom
    pha
    jsl FIRMWARE_BANK + MakeDialog
    bcs End
    lda #KIND_MODELESS
    ldy #DIALOG_KIND
    sta [Result],y
    lda #0

    ;; Takes the parameters away under the two return addresses.
    End:
    pld
    tay
    lda 5,s
    sta 27,s
    lda 3,s
    sta 25,s
    lda 1,s
    sta 23,s
    tsc
    clc
    adc #$0016
    tcs
    tya
    cmp #1
    rtl
.endproc

;; CloseDialog: closes a dialog's window. The Window Manager disposes of its record and its controls.
;; Out: A = 0, carry = clear
.proc CloseDialog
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
    ldx #TOOL_CLOSE_WINDOW
    jsl ToolDispatcher
    ldx #0
    jmp EndWithTwoWords
.endproc

;; GetNewModalDialog: makes a modal dialog and its items from a template.
;; Out: A = the error or 0, carry = set for an error
.proc GetNewModalDialog
    ;; The pointer to the template.
    Template = $06

    ;; The pointer to the dialog.
    Result = $0A

    tsc
    sec
    sbc #0
    tcs
    phd
    inc a
    tcd
    pea 0
    tdc
    clc
    adc #Result
    pha
    lda Template + 2
    pha
    lda Template
    pha
    ldy #DIALOG_TEMPLATE_VISIBLE
    lda [Template],y
    pha
    ldy #DIALOG_TEMPLATE_REFERENCE + 2
    lda [Template],y
    pha
    ldy #DIALOG_TEMPLATE_REFERENCE
    lda [Template],y
    pha
    lda #TEMPLATE_ITEMS
    pha
    jsl FIRMWARE_BANK + MakeFromTemplate
    ldx #0
    jmp EndWithTwoWords
.endproc

;; Makes a modal dialog, and its items from a list of pointers to templates. The parameters are on the stack.
;; Out: A = the error or 0, carry = set for an error
.proc MakeFromTemplate
    ;; The pointer to the dialog.
    NewDialog = $00

    ;; The pointer to the pointer to the next item's template. A pointer of 0 ends the list.
    Items = $04

    ;; The offset in the template of the first pointer.
    FirstItem = $0B

    ;; The long word for the program.
    Reference = $0D

    ;; Not 0 for a dialog that is visible at once.
    Visible = $11

    ;; The pointer to the template, which starts with the rectangle.
    Template = $13

    ;; The pointer to the place for the pointer to the dialog.
    ResultPointer = $17

    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    pha
    pha
    lda Template + 2
    pha
    lda Template
    pha
    lda Visible
    pha
    lda Reference + 2
    pha
    lda Reference
    pha
    ldx #TOOL_NEW_MODAL_DIALOG
    jsl ToolDispatcher
    bcc HasDialog
    brl Fail

    ;; The dialog is there.
    HasDialog:
    pla
    sta NewDialog
    sta [ResultPointer]
    pla
    sta NewDialog + 2
    ldy #2
    sta [ResultPointer],y
    lda Template
    clc
    adc FirstItem
    sta Items
    lda Template + 2
    adc #0
    sta Items + 2

    ;; Is there one more item?
    NextItem:
    lda [Items]
    bne MakeItem
    ldy #2
    lda [Items],y
    beq End

    ;; Makes it. An error of an item doesn't count.
    MakeItem:
    lda NewDialog + 2
    pha
    lda NewDialog
    pha
    ldy #2
    lda [Items],y
    pha
    lda [Items]
    pha
    ldx #TOOL_GET_NEW_D_ITEM
    jsl ToolDispatcher
    lda Items
    clc
    adc #4
    sta Items
    lda Items + 2
    adc #0
    sta Items + 2
    bra NextItem

    ;; Takes the parameters away under the return address.
    End:
    pld
    tay
    lda 10,s
    sta 26,s
    lda 9,s
    sta 25,s
    tsc
    clc
    adc #$0018
    tcs
    tya
    cmp #1
    rtl

    ;; Puts 0 in the caller's result, and ends with the error.
    Fail:
    tax
    pla
    sta [ResultPointer]
    pla
    ldy #2
    sta [ResultPointer],y
    txa
    bra End
.endproc
