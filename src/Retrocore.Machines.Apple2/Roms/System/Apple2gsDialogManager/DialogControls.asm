; retrocore: style=strict
;; The definition procedures of the items that are not ordinary controls, and the action procedure of a dialog's
;; scroll bars.

;; The definition procedure of a text. The messages have the Control Manager's numbers. A message without a routine
;; gets the result 0. The parameters are on the stack.
.proc TextDefinition
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The control's rectangle.
    Rectangle = $04

    ;; The pointer to the text.
    TextPointer = $0C

    ;; Its length.
    Length = $10

    ;; The control's handle.
    DefinedHandle = $15

    ;; The message's parameter.
    Parameter = $19

    ;; The Control Manager's message.
    Message = $1D

    ;; The result for the Control Manager.
    DefinitionResult = $1F

    nop
    tsc
    sec
    sbc #18
    tcs
    phd
    inc a
    tcd
    stz DefinitionResult
    stz DefinitionResult + 2
    lda Message

    ; There is no control yet for the record's size.
    cmp #MESSAGE_RECORD_SIZE
    beq DoMessage
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta Rectangle
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    sta Rectangle + 2
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    sta Rectangle + 4
    ldy #CONTROL_RECTANGLE + 6
    lda [ControlPointer],y
    sta Rectangle + 6

    ;; Goes to what the message needs. The table has the addresses less one, for the rts.
    DoMessage:
    lda Message
    asl a
    tax
    lda FIRMWARE_BANK + TextMessages,x
    pha
    rts
.endproc

;; Where <TextDefinition> goes for the messages from 0 on: to draw, to test for a click, for a new value and for the
;; record's size.
TextMessages:
    .word TextDraw - 1
    .word TextDone - 1
    .word TextTest - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextDraw - 1
    .word TextDone - 1
    .word TextDone - 1
    .word TextSize - 1

;; Ends <TextDefinition>.
.proc TextDone
    ldx #18
    jmp EndDefinition
.endproc

;; Draws the text, with the texts of <ParamText> in it.
.proc TextDraw
    jsr SetTextColors
    ldy #ITEM_DESCRIPTION
    lda [TextDefinition::ControlPointer],y
    sta TextDefinition::TextPointer
    ldy #ITEM_DESCRIPTION + 2
    lda [TextDefinition::ControlPointer],y
    sta TextDefinition::TextPointer + 2
    lda [TextDefinition::TextPointer]
    and #$00FF
    sta TextDefinition::Length
    beq End
    lda TextDefinition::TextPointer
    clc
    adc #1
    sta TextDefinition::TextPointer
    lda TextDefinition::TextPointer + 2
    adc #0
    sta TextDefinition::TextPointer + 2
    pha
    pha
    pha
    lda TextDefinition::TextPointer + 2
    pha
    lda TextDefinition::TextPointer
    pha
    lda TextDefinition::Length
    pha
    jsl FIRMWARE_BANK + InsertParameters
    pla
    sta TextDefinition::Length
    pla
    sta TextDefinition::TextPointer
    pla
    sta TextDefinition::TextPointer + 2
    lda TextDefinition::TextPointer + 2
    pha
    lda TextDefinition::TextPointer
    pha
    lda TextDefinition::Length
    pha
    pea 0
    tdc
    clc
    adc #TextDefinition::Rectangle
    pha

    ; The text starts at the left.
    pea 0
    ldx #TOOL_LE_TEXT_BOX
    jsl ToolDispatcher
    pha
    pha
    lda TextDefinition::TextPointer + 2
    pha
    lda TextDefinition::TextPointer
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends.
    End:
    brl TextDone
.endproc

;; Gives the part of a click.
.proc TextTest
    lda #PART_STATIC_TEXT
    sta TextDefinition::DefinitionResult
    lda #0
    sta TextDefinition::DefinitionResult + 2
    brl TextDone
.endproc

;; Gives the size of the control's record.
.proc TextSize
    lda #SIZE_TEXT_CONTROL
    sta TextDefinition::DefinitionResult
    lda #0
    sta TextDefinition::DefinitionResult + 2
    brl TextDone
.endproc

;; Makes a copy of a text, in a locked block, with the texts of <ParamText> in place of ^0 to ^3. If there is no room,
;; it gives the text itself. The parameters are on the stack, with room for the results.
;; A and the carry have no meaning, except for the error where there is no room.
.proc InsertParameters
    ;; The pointer to the tool set's direct page.
    Page = $00

    ;; The handle of the copy.
    CopyHandle = $04

    ;; The place of the next character.
    Place = $08

    ;; The pointer to a text of <ParamText>.
    Inserted = $0C

    ;; Its length.
    InsertedLength = $10

    ;; The bytes that the block has grown by.
    Room = $12

    ;; The length of the text.
    Length = $17

    ;; The pointer to the text.
    TextPointer = $19

    ;; The length of the copy.
    CopyLength = $1D

    ;; The pointer to the copy.
    Copy = $1F

    tsc
    sec
    sbc #20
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
    pha
    pha
    pea 0
    pea TEXT_ROOM
    ldy #PAGE_USER
    lda [Page],y
    pha
    pea $0010
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HasBlock
    brl NoRoom

    ;; The block for the copy is there.
    HasBlock:
    lda 1,s
    sta CopyHandle
    lda 3,s
    sta CopyHandle + 2
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda [CopyHandle]
    sta Copy
    ldy #2
    lda [CopyHandle],y
    sta Copy + 2
    stz Place
    stz CopyLength
    stz Room

    ;; Is the next character a mark?
    Next:
    ldy Place
    lda [TextPointer],y
    tax
    and #$7F
    cmp #PARAMETER_MARK
    beq CheckDigit
    txa

    ;; Copies the character.
    CopyCharacter:
    ldy CopyLength
    sta [Copy],y
    inc Place
    lda Place
    cmp Length
    bcc CountRoom
    brl Finish

    ;; Must the block grow?
    CountRoom:
    inc CopyLength
    lda CopyLength
    sec
    sbc Room
    cmp #TEXT_GROW
    bcc Next
    lda CopyHandle + 2
    pha
    lda CopyHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    lda #0
    pha
    pha
    lda CopyHandle + 2
    pha
    lda CopyHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    lda 1,s
    clc
    adc #TEXT_GROW
    sta 1,s
    lda 3,s
    adc #0
    sta 3,s
    lda CopyHandle + 2
    pha
    lda CopyHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    lda CopyHandle + 2
    pha
    lda CopyHandle
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda [CopyHandle]
    sta Copy
    ldy #2
    lda [CopyHandle],y
    sta Copy + 2
    lda Room
    clc
    adc #TEXT_GROW
    sta Room
    brl Next

    ;; Does a digit from 0 to 3 follow the mark?
    CheckDigit:
    iny
    cpy Length
    beq CopyCharacter
    lda [TextPointer],y
    and #$7F
    sec
    sbc #'0'
    bmi NotDigit
    cmp #4
    bcc Insert

    ;; It doesn't: copies the mark.
    NotDigit:
    dey
    lda [TextPointer],y
    brl CopyCharacter

    ;; It does: copies the text for it, if there is one.
    Insert:
    asl a
    asl a
    clc
    adc #PAGE_TEXTS
    tay
    lda [Page],y
    sta Inserted
    iny
    iny
    lda [Page],y
    sta Inserted + 2
    lda [Inserted]
    and #$00FF
    beq GoOn
    sta InsertedLength
    ldx #1

    ;; Copies a word of it. The place in the copy goes back by one after an odd number of characters.
    CopyWord:
    txy
    lda [Inserted],y
    ldy CopyLength
    sta [Copy],y
    inx
    inx
    inc CopyLength
    inc CopyLength
    cpx InsertedLength
    bcc CopyWord
    beq CopyWord
    dex
    dex
    cpx InsertedLength
    bne GoOn
    dec CopyLength

    ;; Goes on after the digit.
    GoOn:
    inc Place
    inc Place
    lda Place
    cmp Length
    bcs End
    brl Next

    ;; The copy is complete.
    Finish:
    inc CopyLength

    ;; Takes the parameters away under the return address.
    End:
    pld
    tay
    lda 22,s
    sta 28,s
    lda 21,s
    sta 27,s
    tsc
    clc
    adc #20 + 6
    tcs
    tya
    cmp #1
    rtl

    ;; There is no block: gives the text itself.
    NoRoom:
    tax
    pla
    pla
    lda TextPointer
    sta Copy
    lda TextPointer + 2
    sta Copy + 2
    lda Length
    sta CopyLength
    txa
    bra End
.endproc

;; The definition procedure of a long text, whose length is the item's value. The messages have the Control Manager's
;; numbers. A message without a routine gets the result 0. The parameters are on the stack.
.proc LongTextDefinition
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The control's rectangle.
    Rectangle = $04

    ;; The pointer to the text.
    TextPointer = $0C

    ;; Its length.
    Length = $10

    ;; The control's handle.
    DefinedHandle = $15

    ;; The message's parameter.
    Parameter = $19

    ;; The Control Manager's message.
    Message = $1D

    ;; The result for the Control Manager.
    DefinitionResult = $1F

    nop
    tsc
    sec
    sbc #18
    tcs
    phd
    inc a
    tcd
    stz DefinitionResult
    stz DefinitionResult + 2
    lda Message

    ; There is no control yet for the record's size.
    cmp #MESSAGE_RECORD_SIZE
    beq DoMessage
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta Rectangle
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    sta Rectangle + 2
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    sta Rectangle + 4
    ldy #CONTROL_RECTANGLE + 6
    lda [ControlPointer],y
    sta Rectangle + 6

    ;; Goes to what the message needs.
    DoMessage:
    lda Message
    asl a
    tax
    lda FIRMWARE_BANK + LongTextMessages,x
    pha
    rts
.endproc

;; Where <LongTextDefinition> goes for the messages from 0 on.
LongTextMessages:
    .word LongTextDraw - 1
    .word LongTextDone - 1
    .word LongTextTest - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextDraw - 1
    .word LongTextDone - 1
    .word LongTextDone - 1
    .word LongTextSize - 1

;; Ends <LongTextDefinition>.
.proc LongTextDone
    ldx #18
    jmp EndDefinition
.endproc

;; Draws the text, with the texts of <ParamText> in it.
.proc LongTextDraw
    jsr SetTextColors
    ldy #CONTROL_VALUE
    lda [LongTextDefinition::ControlPointer],y
    sta LongTextDefinition::Length
    beq End
    pha
    pha
    pha
    ldy #ITEM_DESCRIPTION + 2
    lda [LongTextDefinition::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [LongTextDefinition::ControlPointer],y
    pha
    lda LongTextDefinition::Length
    pha
    jsl FIRMWARE_BANK + InsertParameters
    pla
    sta LongTextDefinition::Length
    pla
    sta LongTextDefinition::TextPointer
    pla
    sta LongTextDefinition::TextPointer + 2
    lda LongTextDefinition::TextPointer + 2
    pha
    lda LongTextDefinition::TextPointer
    pha
    lda LongTextDefinition::Length
    pha
    pea 0
    tdc
    clc
    adc #LongTextDefinition::Rectangle
    pha

    ; The text starts at the left.
    pea 0
    lda [LongTextDefinition::DefinedHandle]
    sta LongTextDefinition::ControlPointer
    ldy #2
    lda [LongTextDefinition::DefinedHandle],y
    sta LongTextDefinition::ControlPointer + 2
    ldy #ITEM_TYPE
    lda [LongTextDefinition::ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_LONG_TEXT_2
    bne DrawPlain
    ldx #TOOL_LE_TEXT_BOX2
    jsl ToolDispatcher
    bra DisposeCopy

    ;; It has no changes in it.
    DrawPlain:
    ldx #TOOL_LE_TEXT_BOX
    jsl ToolDispatcher

    ;; Disposes of the copy.
    DisposeCopy:
    pha
    pha
    lda LongTextDefinition::TextPointer + 2
    pha
    lda LongTextDefinition::TextPointer
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends.
    End:
    brl LongTextDone
.endproc

;; Gives the part of a click.
.proc LongTextTest
    lda #PART_LONG_TEXT
    sta LongTextDefinition::DefinitionResult
    lda #0
    sta LongTextDefinition::DefinitionResult + 2
    ldy #ITEM_TYPE
    lda [LongTextDefinition::ControlPointer],y
    and #$FFFF - ITEM_DISABLED
    cmp #ITEM_LONG_TEXT_2
    bne End
    lda #PART_LONG_TEXT_2
    sta LongTextDefinition::DefinitionResult
    lda #0
    sta LongTextDefinition::DefinitionResult + 2

    ;; Ends.
    End:
    brl LongTextDone
.endproc

;; Gives the size of the control's record.
.proc LongTextSize
    lda #SIZE_TEXT_CONTROL
    sta LongTextDefinition::DefinitionResult
    lda #0
    sta LongTextDefinition::DefinitionResult + 2
    brl LongTextDone
.endproc

;; The definition procedure of a line of text to edit. The messages have the Control Manager's numbers. A message
;; without a routine gets the result 0. The parameters are on the stack.
.proc EditLineDefinition
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The control's rectangle.
    Rectangle = $04

    ;; The pointer to the dialog.
    Dialog = $0C

    ;; The handle of the edit record.
    EditHandle = $10

    ;; The pointer to the text to start with.
    TextPointer = $14

    ;; The most characters, and later the text's length.
    Length = $18

    ;; The handle of the line that had the caret.
    FormerHandle = $1A

    ;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above and below the base line, the width and the leading.
    FontInfo = $1E

    ;; The height of a line of text.
    LineHeight = $26

    ;; The rectangle of the text.
    TextRectangle = $28

    ;; The control's handle.
    DefinedHandle = $33

    ;; The message's parameter.
    Parameter = $37

    ;; The Control Manager's message.
    Message = $3B

    ;; The result for the Control Manager.
    DefinitionResult = $3D

    nop
    tsc
    sec
    sbc #48
    tcs
    phd
    inc a
    tcd
    stz DefinitionResult
    stz DefinitionResult + 2
    lda Message

    ; There is no control yet for the record's size.
    cmp #MESSAGE_RECORD_SIZE
    beq DoMessage
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta Rectangle
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    sta Rectangle + 2
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    sta Rectangle + 4
    ldy #CONTROL_RECTANGLE + 6
    lda [ControlPointer],y
    sta Rectangle + 6
    ldy #CONTROL_OWNER
    lda [ControlPointer],y
    sta Dialog
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    sta Dialog + 2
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
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2

    ;; Goes to what the message needs.
    DoMessage:
    lda Message
    asl a
    tax
    lda FIRMWARE_BANK + EditLineMessages,x
    pha
    rts
.endproc

;; Where <EditLineDefinition> goes for the messages from 0 on: to draw, to test for a click, for a new control and to
;; dispose of it, for a new value and for the record's size.
EditLineMessages:
    .word EditLineDraw - 1
    .word EditLineDone - 1
    .word EditLineTest - 1
    .word EditLineMake - 1
    .word EditLineDispose - 1
    .word EditLineDone - 1
    .word EditLineDone - 1
    .word EditLineDone - 1
    .word EditLineDone - 1
    .word EditLineDraw - 1
    .word EditLineDone - 1
    .word EditLineDone - 1
    .word EditLineSize - 1

;; Ends <EditLineDefinition>.
.proc EditLineDone
    ldx #48
    jmp EndDefinition
.endproc

;; Draws the frame, and has LineEdit draw the text.
.proc EditLineDraw
    jsr SetTextColors
    pea 0
    ldx #TOOL_SET_SOLID_PEN_PAT
    jsl ToolDispatcher
    pea 2
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditLineDefinition::Rectangle
    pha
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    pea 1
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditLineDefinition::Rectangle
    pha
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditLineDefinition::Rectangle
    pha
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    lda [EditLineDefinition::DefinedHandle]
    sta EditLineDefinition::ControlPointer
    ldy #2
    lda [EditLineDefinition::DefinedHandle],y
    sta EditLineDefinition::ControlPointer + 2
    ldy #ITEM_DESCRIPTION + 2
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldx #TOOL_LE_UPDATE
    jsl ToolDispatcher
    brl EditLineDone
.endproc

;; Gives the part of a click, and has the caret go to this line.
.proc EditLineTest
    lda #PART_EDIT_LINE
    sta EditLineDefinition::DefinitionResult
    lda #0
    sta EditLineDefinition::DefinitionResult + 2
    lda [EditLineDefinition::DefinedHandle]
    sta EditLineDefinition::ControlPointer
    ldy #2
    lda [EditLineDefinition::DefinedHandle],y
    sta EditLineDefinition::ControlPointer + 2
    ldy #DIALOG_EDITED
    lda [EditLineDefinition::Dialog],y
    beq Activate
    ldy #ITEM_NUMBER
    cmp [EditLineDefinition::ControlPointer],y
    bne Other
    brl EditLineDone

    ;; Another line has the caret.
    Other:
    tax
    pha
    pha
    lda EditLineDefinition::Dialog + 2
    pha
    lda EditLineDefinition::Dialog
    pha
    phx
    ldx #TOOL_GET_CONTROL_D_ITEM
    jsl ToolDispatcher
    pla
    sta EditLineDefinition::FormerHandle
    pla
    sta EditLineDefinition::FormerHandle + 2
    lda EditLineDefinition::FormerHandle
    bne Deactivate
    lda EditLineDefinition::FormerHandle
    beq Activate

    ;; That line loses it.
    Deactivate:
    lda [EditLineDefinition::FormerHandle]
    sta EditLineDefinition::ControlPointer
    ldy #2
    lda [EditLineDefinition::FormerHandle],y
    sta EditLineDefinition::ControlPointer + 2
    ldy #ITEM_DESCRIPTION + 2
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher

    ;; This one gets it, at the start of the text.
    Activate:
    lda [EditLineDefinition::DefinedHandle]
    sta EditLineDefinition::ControlPointer
    ldy #2
    lda [EditLineDefinition::DefinedHandle],y
    sta EditLineDefinition::ControlPointer + 2
    ldy #ITEM_NUMBER
    lda [EditLineDefinition::ControlPointer],y
    ldy #DIALOG_EDITED
    sta [EditLineDefinition::Dialog],y
    ldy #ITEM_DESCRIPTION
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::EditHandle
    ldy #ITEM_DESCRIPTION + 2
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::EditHandle + 2
    lda #0
    pha
    pha
    lda EditLineDefinition::EditHandle + 2
    pha
    lda EditLineDefinition::EditHandle
    pha
    ldx #TOOL_LE_SET_SELECT
    jsl ToolDispatcher
    lda EditLineDefinition::EditHandle + 2
    pha
    lda EditLineDefinition::EditHandle
    pha
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher
    brl EditLineDone
.endproc

;; Makes the edit record for a new control, with the text to start with.
.proc EditLineMake
    ldy #ITEM_DESCRIPTION
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::TextPointer
    ldy #ITEM_DESCRIPTION + 2
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::TextPointer + 2
    ldy #CONTROL_VALUE
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::Length

    ; This word isn't used.
    ldy #CONTROL_PROCEDURE
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::FormerHandle
    pea 0
    tdc
    clc
    adc #EditLineDefinition::Rectangle
    pha
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditLineDefinition::FontInfo
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda EditLineDefinition::FontInfo
    clc
    adc EditLineDefinition::FontInfo + 2
    adc EditLineDefinition::FontInfo + 6
    sta EditLineDefinition::LineHeight
    lda EditLineDefinition::Rectangle
    sta EditLineDefinition::TextRectangle
    lda EditLineDefinition::Rectangle + 2
    sta EditLineDefinition::TextRectangle + 2
    lda EditLineDefinition::Rectangle + 4
    sta EditLineDefinition::TextRectangle + 4
    lda EditLineDefinition::Rectangle + 6
    sta EditLineDefinition::TextRectangle + 6

    ; The text is in the middle of the rectangle's height.
    lda EditLineDefinition::Rectangle + 4
    sec
    sbc EditLineDefinition::Rectangle
    sbc EditLineDefinition::LineHeight
    lsr a
    tax
    pea 0
    tdc
    clc
    adc #EditLineDefinition::TextRectangle
    pha
    pea 4
    phx
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pha
    pha
    pea 0
    tdc
    clc
    adc #EditLineDefinition::TextRectangle
    pha
    pea 0
    tdc
    clc
    adc #EditLineDefinition::Rectangle
    pha
    lda EditLineDefinition::Length
    pha
    ldx #TOOL_LE_NEW
    jsl ToolDispatcher
    pla
    sta EditLineDefinition::EditHandle
    pla
    sta EditLineDefinition::EditHandle + 2
    lda EditLineDefinition::EditHandle + 2
    pha
    lda EditLineDefinition::EditHandle
    pha
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher
    lda EditLineDefinition::TextPointer
    bne SetText
    lda EditLineDefinition::TextPointer + 2
    beq Store

    ;; Has the edit record take the text.
    SetText:
    lda [EditLineDefinition::TextPointer]
    and #$00FF
    sta EditLineDefinition::Length
    lda EditLineDefinition::TextPointer
    clc
    adc #1
    sta EditLineDefinition::TextPointer
    lda EditLineDefinition::TextPointer + 2
    adc #0
    sta EditLineDefinition::TextPointer + 2
    lda EditLineDefinition::TextPointer + 2
    pha
    lda EditLineDefinition::TextPointer
    pha
    lda EditLineDefinition::Length
    pha
    lda EditLineDefinition::EditHandle + 2
    pha
    lda EditLineDefinition::EditHandle
    pha
    ldx #TOOL_LE_SET_TEXT
    jsl ToolDispatcher

    ;; The control gets the handle. The dialog's first line also gets the caret, with all its text selected.
    Store:
    lda [EditLineDefinition::DefinedHandle]
    sta EditLineDefinition::ControlPointer
    ldy #2
    lda [EditLineDefinition::DefinedHandle],y
    sta EditLineDefinition::ControlPointer + 2
    ldy #ITEM_DESCRIPTION
    lda EditLineDefinition::EditHandle
    sta [EditLineDefinition::ControlPointer],y
    iny
    iny
    lda EditLineDefinition::EditHandle + 2
    sta [EditLineDefinition::ControlPointer],y
    ldy #CONTROL_OWNER
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::Dialog
    ldy #CONTROL_OWNER + 2
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::Dialog + 2
    ldy #DIALOG_EDITED
    lda [EditLineDefinition::Dialog],y
    bne End
    lda EditLineDefinition::Dialog + 2
    pha
    lda EditLineDefinition::Dialog
    pha
    ldy #ITEM_NUMBER
    lda [EditLineDefinition::ControlPointer],y
    pha
    pea 0
    pea TEXT_END
    ldx #TOOL_SELECT_I_TEXT
    jsl ToolDispatcher

    ;; Ends.
    End:
    brl EditLineDone
.endproc

;; Disposes of the edit record, and has the dialog have no line with the caret if it was this one.
.proc EditLineDispose
    ldy #CONTROL_OWNER
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::Dialog
    ldy #CONTROL_OWNER + 2
    lda [EditLineDefinition::ControlPointer],y
    sta EditLineDefinition::Dialog + 2
    ldy #DIALOG_EDITED
    lda [EditLineDefinition::Dialog],y
    beq Dispose
    ldy #ITEM_NUMBER
    cmp [EditLineDefinition::ControlPointer],y
    bne Dispose
    lda #0
    ldy #DIALOG_EDITED
    sta [EditLineDefinition::Dialog],y

    ;; Disposes of it.
    Dispose:
    ldy #ITEM_DESCRIPTION + 2
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldy #ITEM_DESCRIPTION
    lda [EditLineDefinition::ControlPointer],y
    pha
    ldx #TOOL_LE_DISPOSE
    jsl ToolDispatcher
    brl EditLineDone
.endproc

;; Gives the size of the control's record.
.proc EditLineSize
    lda #SIZE_ITEM_CONTROL
    sta EditLineDefinition::DefinitionResult
    lda #0
    sta EditLineDefinition::DefinitionResult + 2
    brl EditLineDone
.endproc

;; The action procedure of a dialog's scroll bar: while the button is down in a part of it, the program's action
;; procedure scrolls, and gives the new value. The parameters are on the stack.
.proc ScrollItem
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The program's action procedure, or 0.
    ScrollAction = $04

    ;; The handle of the item's control.
    ControlHandle = $0B

    ;; The part of the scroll bar.
    Part = $0F

    nop
    tsc
    sec
    sbc #8
    tcs
    phd
    inc a
    tcd
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #ITEM_SCROLL_ACTION
    lda [ControlPointer],y
    sta ScrollAction
    ldy #ITEM_SCROLL_ACTION + 2
    lda [ControlPointer],y
    sta ScrollAction + 2
    lda ScrollAction
    bne CheckUp
    lda ScrollAction + 2
    beq End

    ;; There is one, and there is room for its result. Which part is it?
    CheckUp:
    pha
    lda Part
    cmp #PART_UP
    bne CheckDown
    lda #SCROLL_LINE_UP
    bra Scroll

    ;; Is it the down arrow?
    CheckDown:
    cmp #PART_DOWN
    bne CheckPageUp
    lda #SCROLL_LINE_DOWN
    bra Scroll

    ;; Is it above the thumb?
    CheckPageUp:
    cmp #PART_PAGE_UP
    bne CheckPageDown
    lda #SCROLL_PAGE_UP
    bra Scroll

    ;; Is it below the thumb?
    CheckPageDown:
    cmp #PART_PAGE_DOWN
    bne CheckThumb
    lda #SCROLL_PAGE_DOWN
    bra Scroll

    ;; Is it the thumb?
    CheckThumb:
    cmp #PART_THUMB
    bne OtherPart
    lda #SCROLL_THUMB
    bra Scroll

    ;; It is no part that scrolls.
    OtherPart:
    pla
    bra End

    ;; Calls the action procedure, and sets the value that it gives.
    Scroll:
    pha
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    pha
    ldy #CONTROL_OWNER
    lda [ControlPointer],y
    pha
    ldy #ITEM_NUMBER
    lda [ControlPointer],y
    pha
    lda ScrollAction
    ldx ScrollAction + 1
    jsl FIRMWARE_BANK + CallPointer
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Takes the parameters away under the return address.
    End:
    pld
    tay
    lda 10,s
    sta 16,s
    lda 9,s
    sta 15,s
    tsc
    clc
    adc #8 + 6
    tcs
    tya
    cmp #1
    rtl
.endproc

;; The definition procedure of an item that the program draws. The messages have the Control Manager's numbers. A
;; message without a routine gets the result 0. The parameters are on the stack.
.proc UserItemDefinition
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The pointer to the dialog.
    Dialog = $0C

    ;; The pointer to the program's routine that draws it, or 0.
    DrawProcedure = $10

    ;; The control's handle.
    DefinedHandle = $17

    ;; The message's parameter.
    Parameter = $1B

    ;; The Control Manager's message.
    Message = $1F

    ;; The result for the Control Manager.
    DefinitionResult = $21

    nop
    tsc
    sec
    sbc #20
    tcs
    phd
    inc a
    tcd
    stz DefinitionResult
    stz DefinitionResult + 2
    lda Message

    ; There is no control yet for the record's size.
    cmp #MESSAGE_RECORD_SIZE
    beq DoMessage
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_OWNER
    lda [ControlPointer],y
    sta Dialog
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    sta Dialog + 2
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
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2

    ;; Goes to what the message needs.
    DoMessage:
    lda Message
    asl a
    tax
    lda FIRMWARE_BANK + UserItemMessages,x
    pha
    rts
.endproc

;; Where <UserItemDefinition> goes for the messages from 0 on.
UserItemMessages:
    .word UserItemDraw - 1
    .word UserItemDone - 1
    .word UserItemTest - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemDraw - 1
    .word UserItemDone - 1
    .word UserItemDone - 1
    .word UserItemSize - 1

;; Ends <UserItemDefinition>.
.proc UserItemDone
    ldx #20
    jmp EndDefinition
.endproc

;; Has the program draw the item, with the dialog's pointer and the item's number on the stack.
.proc UserItemDraw
    ldy #ITEM_DESCRIPTION
    lda [UserItemDefinition::ControlPointer],y
    sta UserItemDefinition::DrawProcedure
    ldy #ITEM_DESCRIPTION + 2
    lda [UserItemDefinition::ControlPointer],y
    sta UserItemDefinition::DrawProcedure + 2
    lda UserItemDefinition::DrawProcedure
    bne Call
    lda UserItemDefinition::DrawProcedure + 2
    beq End

    ;; There is a routine.
    Call:
    lda UserItemDefinition::Dialog + 2
    pha
    lda UserItemDefinition::Dialog
    pha
    ldy #ITEM_NUMBER
    lda [UserItemDefinition::ControlPointer],y
    pha
    lda UserItemDefinition::DrawProcedure
    ldx UserItemDefinition::DrawProcedure + 1
    jsl FIRMWARE_BANK + CallPointer

    ;; Ends.
    End:
    brl UserItemDone
.endproc

;; Gives the part of a click.
.proc UserItemTest
    lda #PART_USER_ITEM
    sta UserItemDefinition::DefinitionResult
    lda #0
    sta UserItemDefinition::DefinitionResult + 2
    brl UserItemDone
.endproc

;; Gives the size of the control's record.
.proc UserItemSize
    lda #SIZE_ITEM_CONTROL
    sta UserItemDefinition::DefinitionResult
    lda #0
    sta UserItemDefinition::DefinitionResult + 2
    brl UserItemDone
.endproc

;; The definition procedure of an icon. The messages have the Control Manager's numbers. A message without a routine
;; gets the result 0. The parameters are on the stack.
.proc IconDefinition
    ;; The pointer to its record.
    ControlPointer = $00

    ;; The control's rectangle.
    Rectangle = $04

    ;; The pointer to the dialog.
    Dialog = $0C

    ;; The handle of the icon.
    IconHandle = $10

    ;; The pointer to it.
    Icon = $14

    ;; The control's handle.
    DefinedHandle = $1B

    ;; The message's parameter.
    Parameter = $1F

    ;; The Control Manager's message.
    Message = $23

    ;; The result for the Control Manager.
    DefinitionResult = $25

    nop
    tsc
    sec
    sbc #24
    tcs
    phd
    inc a
    tcd
    stz DefinitionResult
    stz DefinitionResult + 2
    lda Message

    ; There is no control yet for the record's size.
    cmp #MESSAGE_RECORD_SIZE
    beq DoMessage
    lda [DefinedHandle]
    sta ControlPointer
    ldy #2
    lda [DefinedHandle],y
    sta ControlPointer + 2
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta Rectangle
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    sta Rectangle + 2
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    sta Rectangle + 4
    ldy #CONTROL_RECTANGLE + 6
    lda [ControlPointer],y
    sta Rectangle + 6
    ldy #CONTROL_OWNER
    lda [ControlPointer],y
    sta Dialog
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    sta Dialog + 2

    ;; Goes to what the message needs.
    DoMessage:
    lda Message
    asl a
    tax
    lda FIRMWARE_BANK + IconMessages,x
    pha
    rts
.endproc

;; Where <IconDefinition> goes for the messages from 0 on.
IconMessages:
    .word IconDraw - 1
    .word IconDone - 1
    .word IconTest - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconDraw - 1
    .word IconDone - 1
    .word IconDone - 1
    .word IconSize - 1

;; Ends <IconDefinition>.
.proc IconDone
    ldx #24
    jmp EndDefinition
.endproc

;; Draws the icon at the item's top left corner.
.proc IconDraw
    ;; The record of the icon's place in memory: the line's control byte.
    IconMode = $0F

    ;; The pointer to the image.
    IconImage = $11

    ;; The bytes of a line.
    IconRowBytes = $15

    ;; The rectangle.
    IconBounds = $17

    ldy #ITEM_DESCRIPTION
    lda [IconDefinition::ControlPointer],y
    sta IconDefinition::IconHandle
    ldy #ITEM_DESCRIPTION + 2
    lda [IconDefinition::ControlPointer],y
    sta IconDefinition::IconHandle + 2
    lda IconDefinition::IconHandle + 2
    pha
    lda IconDefinition::IconHandle
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda [IconDefinition::IconHandle]
    sta IconDefinition::Icon
    ldy #2
    lda [IconDefinition::IconHandle],y
    sta IconDefinition::Icon + 2
    tsc
    sec
    sbc #16
    tcs

    ; The parameters for <PPToPort>. The record comes in the 16 bytes before them.
    pea 0
    inc a
    pha
    pei (IconDefinition::Icon + 2)
    pei (IconDefinition::Icon)
    pei (IconDefinition::Rectangle + 2)
    pei (IconDefinition::Rectangle)
    pea 0
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    and #MODE_640
    tax
    sta IconMode,s
    lda IconDefinition::Icon
    clc
    adc #ICON_IMAGE
    sta IconImage,s
    lda IconDefinition::Icon + 2
    adc #0
    sta IconImage + 2,s
    ldy #RECTANGLE_RIGHT
    lda [IconDefinition::Icon],y
    sec
    ldy #RECTANGLE_LEFT
    sbc [IconDefinition::Icon],y
    lsr a
    txy
    beq StoreBytes
    lsr a

    ;; The bytes of a line are half of the pixels, or a fourth with 640 in a line.
    StoreBytes:
    sta IconRowBytes,s
    lda [IconDefinition::Icon]
    sta IconBounds,s
    ldy #2
    lda [IconDefinition::Icon],y
    sta IconBounds + 2,s
    ldy #4
    lda [IconDefinition::Icon],y
    sta IconBounds + 4,s
    ldy #6
    lda [IconDefinition::Icon],y
    sta IconBounds + 6,s
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher
    tsc
    clc
    adc #16
    tcs
    lda IconDefinition::IconHandle + 2
    pha
    lda IconDefinition::IconHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    brl IconDone
.endproc

;; Gives the part of a click.
.proc IconTest
    lda #PART_ICON
    sta IconDefinition::DefinitionResult
    lda #0
    sta IconDefinition::DefinitionResult + 2
    brl IconDone
.endproc

;; Gives the size of the control's record.
.proc IconSize
    lda #SIZE_ITEM_CONTROL
    sta IconDefinition::DefinitionResult
    lda #0
    sta IconDefinition::DefinitionResult + 2
    brl IconDone
.endproc

;; Does nothing. The calls $2D15, $3015 and $3115 have it.
.proc DialogReserved
    rtl
.endproc

;; The definition procedure of a picture does nothing.
.proc PictureDefinition
    rtl
.endproc

;; Has text be black on white.
.proc SetTextColors
    pea 0
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pea $FFFF
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    rts
.endproc
