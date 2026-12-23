; retrocore: style=strict
;; The definition procedures of static texts and pictures, which are called as those of a program.

;; Handles a message to a static text. The caller pushes room for a long result, the message, a long word and the
;; control's handle, and the routine takes the last three away.
;;
;; The control's block is locked during the call, but not for the size of the record, for which there is no control.
;; Out: carry = clear
.proc StaticTextDefinition
    ;; The caller's direct page.
    PageBefore = $01

    ;; The caller's data bank.
    BankBefore = $03

    ;; The pointer to the control's record.
    DataPointer = $04

    ;; The return address.
    ReturnTo = $08

    ;; The control's handle.
    ControlToUse = $0B

    ;; The long word.
    ParameterLong = $0F

    ;; The message.
    MessageNumber = $13

    ;; The result.
    AnswerLong = $15

    pha
    pha
    phb
    phd
    phk
    plb
    tsc
    tcd
    lda MessageNumber
    cmp #MESSAGE_RECORD_SIZE
    beq HasRecord
    ldy #HANDLE_ATTRIBUTES
    lda [ControlToUse],y
    ora #ATTRIBUTE_LOCKED
    sta [ControlToUse],y
    lda [ControlToUse]
    sta DataPointer
    ldy #2
    lda [ControlToUse],y
    sta DataPointer + 2

    ;; The pointer to the record is there, if there is one.
    HasRecord:
    lda MessageNumber
    cmp #MESSAGES_KNOWN
    bcc Known
    lda #MESSAGE_THUMB

    ;; Another message goes where <MESSAGE_THUMB> does, which does nothing.
    Known:
    asl a
    tax
    jsr (StaticTextMessages,x)
    sta AnswerLong
    stx AnswerLong + 2
    lda MessageNumber
    cmp #MESSAGE_RECORD_SIZE
    beq End
    ldy #HANDLE_ATTRIBUTES
    lda [ControlToUse],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ControlToUse],y

    ;; Moves the return address over the parameters.
    End:
    lda ReturnTo
    sta ParameterLong + 3
    lda ReturnTo + 1
    sta MessageNumber
    tsc
    pld
    plb
    clc
    adc #17
    tcs
    rtl
.endproc

;; The routines of a static text's messages.
StaticTextMessages:
    .word DrawStaticText
    .word IgnoreTextMessage
    .word TestStaticText
    .word InitializeStaticText
    .word DisposeStaticText
    .word DrawStaticText
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word DrawStaticText
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word StaticTextRecordSize
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage
    .word IgnoreTextMessage

;; The message for the size of the control's record.
;; Out: A = the size, X = 0
.proc StaticTextRecordSize
    lda #CONTROL_RECORD_SIZE
    ldx #0
    rts
.endproc

;; Gives 0 for a message that the control doesn't handle.
;; Out: A = 0, X = 0
.proc IgnoreTextMessage
    lda #0
    tax
    rts
.endproc

;; The message for a control that goes away: releases its text if it is a resource.
.proc DisposeStaticText
    jsr LoadReferenceKind
    cmp #REFERENCE_RESOURCE
    bne End
    pea RESOURCE_TEXT
    jsr LoadTextReference
    phx
    pha
    jsr ReleaseResource

    ;; Gives 0.
    End:
    lda #0
    tax
    rts
.endproc

;; The message for a new static text: takes the reference to the text from the template.
;;
;; The length of a text whose reference is a pointer goes where other controls have their value. The justification
;; isn't taken, a bug of Apple's: the routine compares 0 with 9, not the template's number of parameters. So it stays
;; 0, and the text is drawn from the left.
.proc InitializeStaticText
    ;; The pointer to the template.
    Template = $0F

    jsr LoadReferenceKind
    cmp #0
    bne TakeReference
    ldy #TEXT_TEMPLATE_LENGTH
    lda [Template],y
    ldy #CONTROL_VALUE
    sta [StaticTextDefinition::DataPointer],y

    ;; Takes the reference.
    TakeReference:
    ldy #TEXT_TEMPLATE_REFERENCE_TO
    lda [Template],y
    tax
    iny
    iny
    lda [Template],y
    ldy #CONTROL_DATA + 2
    sta [StaticTextDefinition::DataPointer],y
    dey
    dey
    txa
    sta [StaticTextDefinition::DataPointer],y
    ldy #TEXT_RECORD_JUSTIFICATION
    lda #0
    sta [StaticTextDefinition::DataPointer],y
    tyx
    ldy #0
    cmp #COUNT_WITH_JUSTIFICATION
    bcc End
    ldy #TEXT_TEMPLATE_JUSTIFICATION
    lda [Template],y
    txy
    sta [StaticTextDefinition::DataPointer],y

    ;; Gives 0.
    End:
    lda #0
    tax
    rts
.endproc

;; The message to test a place: all of an active control is one part.
;; Out: A = 1, or 0 for an inactive control, X = 0
.proc TestStaticText
    ldy #CONTROL_HIGHLIGHT
    lda [StaticTextDefinition::DataPointer],y
    and #$00FF
    cmp #PART_INACTIVE
    beq Inactive
    lda #1
    ldx #0
    rts

    ;; The control is inactive.
    Inactive:
    lda #0
    ldx #0
    rts
.endproc

;; The message to draw a static text, unless it is for one part only. With <TEXT_SUBSTITUTE>, the texts of
;; <SetCtlParamPtr> take the place of the marks in it first.
.proc DrawStaticText
    ;; The low word of the pointer to the text.
    PointerLow = $03

    ;; Its high word.
    PointerHigh = $05

    ;; The handle of the text with the marks replaced, in place of the message's long word.
    TextHandle = $0F

    ;; The handle to unlock, with the direct page on the stack.
    LockedHandle = $03

    lda StaticTextDefinition::ParameterLong
    beq DrawAll
    brl End

    ;; It is to be drawn.
    DrawAll:
    ldy #CONTROL_FLAGS
    lda [StaticTextDefinition::DataPointer],y
    and #TEXT_SUBSTITUTE
    bne Substitute
    brl DrawPlainText

    ;; Makes the text with the marks replaced, draws it, and frees it.
    Substitute:
    pha
    pha
    lda [StaticTextDefinition::DataPointer],y
    and #TEXT_PASCAL_STRINGS
    pha
    pha
    pha
    ldx #TOOL_GET_CTL_PARAM_PTR
    jsl ToolDispatcher
    pha
    pha
    jsr LoadReferenceKind
    pha
    jsr LoadTextReference
    phx
    pha
    jsr MakeTextPointer
    ldy #CONTROL_VALUE
    lda [StaticTextDefinition::DataPointer],y
    pha
    ldx #TOOL_COMPILE_TEXT
    jsl ToolDispatcher
    pla
    sta TextHandle
    pla
    sta TextHandle + 2
    pha
    pha
    pei (TextHandle + 2)
    pei (TextHandle)
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    plx
    pha
    pha
    pha
    ldy #HANDLE_ATTRIBUTES
    lda [TextHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [TextHandle],y
    dey
    dey
    lda [TextHandle],y
    tax
    lda [TextHandle]
    sta PointerLow,s
    txa
    sta PointerHigh,s
    lda StaticTextDefinition::DataPointer
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda StaticTextDefinition::DataPointer + 2
    adc #0
    pha
    phx
    ldy #TEXT_RECORD_JUSTIFICATION
    lda [StaticTextDefinition::DataPointer],y
    pha
    ldx #TOOL_LE_TEXT_BOX2
    jsl ToolDispatcher
    pei (TextHandle + 2)
    pei (TextHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bra Unlock

    ;; Draws the text as it is.
    DrawPlainText:
    pha
    pha
    jsr LoadReferenceKind
    pha
    jsr LoadTextReference
    phx
    pha
    jsr MakeTextPointer
    ldy #CONTROL_VALUE
    lda [StaticTextDefinition::DataPointer],y
    pha
    lda StaticTextDefinition::DataPointer
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda StaticTextDefinition::DataPointer + 2
    adc #0
    pha
    phx
    ldy #TEXT_RECORD_JUSTIFICATION
    lda [StaticTextDefinition::DataPointer],y
    pha
    ldx #TOOL_LE_TEXT_BOX2
    jsl ToolDispatcher

    ;; Unlocks the block of the text.
    Unlock:
    jsr LoadReferenceKind
    tax
    beq End
    cmp #REFERENCE_HANDLE
    beq IsHandle
    jsr LoadTextReference
    jsr LoadText
    bra ClearLock

    ;; The reference is the handle.
    IsHandle:
    jsr LoadTextReference

    ;; The handle is in A and X: clears the bit in the record of the block.
    ClearLock:
    phx
    pha
    phd
    tsc
    tcd
    ldy #HANDLE_ATTRIBUTES
    lda [LockedHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [LockedHandle],y
    pld
    pla
    pla

    ;; Gives 0.
    End:
    lda #0
    tax
    rts
.endproc

;; Makes a pointer from the reference to a text. The block of a handle or a resource is locked, and its size stored as
;; the text's length.
;;
;; The caller pushes a long result, the kind and the reference, and the routine takes the last two away. While the
;; direct page is on the stack, the variables have the same places there.
.proc MakeTextPointer
    ;; The low word of the reference.
    ReferenceLow = $03

    ;; Its high word.
    ReferenceHigh = $05

    ;; Its kind.
    ReferenceKind = $07

    ;; The low word of the pointer.
    ResultLow = $09

    ;; Its high word.
    ResultHigh = $0B

    ;; The reference, and then the handle.
    Reference = $03

    ;; Its kind.
    Kind = $07

    ;; The pointer to the text.
    TextPointer = $09

    lda ReferenceKind,s
    and #REFERENCE_KIND_MASK
    beq IsPointer
    cmp #REFERENCE_HANDLE
    beq IsHandle
    lda ReferenceHigh,s
    tax
    lda ReferenceLow,s
    jsr LoadText
    sta ReferenceLow,s
    txa
    sta ReferenceHigh,s

    ;; The handle is there.
    IsHandle:
    tsc
    phd
    tcd
    ldy #HANDLE_ATTRIBUTES
    lda [Reference],y
    ora #ATTRIBUTE_LOCKED
    sta [Reference],y
    lda [Reference]
    sta TextPointer
    dey
    dey
    lda [Reference],y
    sta TextPointer + 2
    pha
    pha
    pei (Reference + 2)
    pei (Reference)
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    plx
    pla
    pld
    ldy #CONTROL_VALUE
    txa
    sta [StaticTextDefinition::DataPointer],y

    ;; Takes the parameters away.
    Exit:
    plx
    pla
    pla
    pla
    phx
    rts

    ;; The reference is the pointer.
    IsPointer:
    lda ReferenceLow,s
    sta ResultLow,s
    lda ReferenceHigh,s
    sta ResultHigh,s
    bra Exit
.endproc

;; Loads the resource with a text.
;; In: A = the low word of its number, X = its high word
;; Out: A = the low word of the handle, X = its high word
.proc LoadText
    pha
    pha
    pea RESOURCE_TEXT
    phx
    pha
    jsr LoadResourceHandle
    pla
    plx
    rts
.endproc

;; Out: A = the low word of the control's reference to its text, X = its high word
.proc LoadTextReference
    ldy #CONTROL_DATA + 2
    lda [StaticTextDefinition::DataPointer],y
    tax
    dey
    dey
    lda [StaticTextDefinition::DataPointer],y
    rts
.endproc

;; Out: A = the kind of that reference
.proc LoadReferenceKind
    ldy #CONTROL_MORE_FLAGS
    lda [StaticTextDefinition::DataPointer],y
    and #REFERENCE_KIND_MASK
    rts
.endproc

;; Handles a message to a picture. The caller pushes room for a long result, the message, a long word and the
;; control's handle, and the routine takes the last three away.
;; Out: carry = clear
.proc PictureControlDefinition
    pha
    pha
    phb
    phd
    phk
    plb
    tsc
    tcd
    lda StaticTextDefinition::MessageNumber
    cmp #MESSAGE_RECORD_SIZE
    beq HasRecord
    lda [StaticTextDefinition::ControlToUse]
    sta StaticTextDefinition::DataPointer
    ldy #2
    lda [StaticTextDefinition::ControlToUse],y
    sta StaticTextDefinition::DataPointer + 2

    ;; The pointer to the record is there, if there is one.
    HasRecord:
    lda StaticTextDefinition::MessageNumber
    cmp #MESSAGES_KNOWN
    bcc Known
    lda #MESSAGE_THUMB

    ;; Another message goes where <MESSAGE_THUMB> does, which does nothing.
    Known:
    asl a
    tax
    jsr (PictureMessages,x)
    sta StaticTextDefinition::AnswerLong
    stx StaticTextDefinition::AnswerLong + 2
    lda StaticTextDefinition::ReturnTo
    sta StaticTextDefinition::ParameterLong + 3
    lda StaticTextDefinition::ReturnTo + 1
    sta StaticTextDefinition::MessageNumber
    tsc
    pld
    plb
    clc
    adc #17
    tcs
    rtl
.endproc

;; The routines of a picture's messages.
PictureMessages:
    .word DrawPictureControl
    .word IgnorePictureMessage
    .word TestPicture
    .word InitializePicture
    .word IgnorePictureMessage
    .word DrawPictureControl
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word DrawPictureControl
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word PictureRecordSize
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage
    .word IgnorePictureMessage

;; The message for the size of the control's record.
;; Out: A = the size, X = 0
.proc PictureRecordSize
    lda #CONTROL_RECORD_SIZE
    ldx #0
    rts
.endproc

;; Gives 0 for a message that the control doesn't handle.
;; Out: A = 0, X = 0
.proc IgnorePictureMessage
    lda #0
    tax
    rts
.endproc

;; The message for a new picture: takes its reference from the template. If the bottom of the control's rectangle is
;; 0, the control gets the size of the picture.
.proc InitializePicture
    ;; The pointer to the template.
    Template = $0F

    ;; The picture's handle, and then the pointer to it.
    PicturePointer = $0F

    ldy #TEXT_TEMPLATE_REFERENCE_TO + 2
    lda [Template],y
    tax
    dey
    dey
    lda [Template],y
    ldy #CONTROL_DATA
    sta [StaticTextDefinition::DataPointer],y
    iny
    iny
    txa
    sta [StaticTextDefinition::DataPointer],y
    ldy #CONTROL_RECTANGLE + 4
    lda [StaticTextDefinition::DataPointer],y
    bne End
    pha
    pha
    jsr PushPictureReference
    jsr MakePictureHandle
    pla
    sta PicturePointer
    pla
    sta PicturePointer + 2
    lda [PicturePointer]
    tax
    ldy #HANDLE_BLOCK + 2
    lda [PicturePointer],y
    sta PicturePointer + 2
    stx PicturePointer
    ldy #PICTURE_BOTTOM
    lda [PicturePointer],y
    sec
    ldy #PICTURE_TOP
    sbc [PicturePointer],y
    clc
    ldy #CONTROL_RECTANGLE
    adc [StaticTextDefinition::DataPointer],y
    ldy #CONTROL_RECTANGLE + 4
    sta [StaticTextDefinition::DataPointer],y
    ldy #PICTURE_RIGHT
    lda [PicturePointer],y
    sec
    ldy #PICTURE_LEFT
    sbc [PicturePointer],y
    clc
    ldy #CONTROL_RECTANGLE + 2
    adc [StaticTextDefinition::DataPointer],y
    ldy #CONTROL_RECTANGLE + 6
    sta [StaticTextDefinition::DataPointer],y

    ;; Gives 0.
    End:
    lda #0
    tax
    rts
.endproc

;; The message to test a place: a picture has no parts.
;; Out: A = 0, X = 0
.proc TestPicture
    lda #0
    ldx #0
    rts
.endproc

;; The message to draw a picture.
.proc DrawPictureControl
    pha
    pha
    jsr PushPictureReference
    jsr MakePictureHandle
    lda StaticTextDefinition::DataPointer
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda StaticTextDefinition::DataPointer + 2
    adc #0
    pha
    phx
    ldx #TOOL_DRAW_PICTURE
    jsl ToolDispatcher
    lda #0
    tax
    rts
.endproc

;; Pushes the reference to the picture, under the return address.
.proc PushPictureReference
    plx
    ldy #CONTROL_DATA + 2
    lda [StaticTextDefinition::DataPointer],y
    pha
    dey
    dey
    lda [StaticTextDefinition::DataPointer],y
    pha
    phx
    rts
.endproc

;; Makes a handle from the reference to a picture. One that isn't a handle counts as a resource.
;;
;; The caller pushes a long result and the reference, and the routine takes the reference away.
.proc MakePictureHandle
    ;; The low word of the reference, once the return address is off the stack.
    HandleLow = $01

    ;; The low word of the reference, or its high word without the return address.
    ReferenceLow = $03

    ;; Its high word, or the result's low word.
    ReferenceHigh = $05

    ;; The low word of the result, or its high word.
    ResultLow = $07

    ldy #CONTROL_MORE_FLAGS
    lda [StaticTextDefinition::DataPointer],y
    and #REFERENCE_KIND_MASK
    cmp #REFERENCE_HANDLE
    beq IsHandle
    lda ReferenceLow,s
    tax
    lda ReferenceHigh,s
    pha
    pha
    pea RESOURCE_PICTURE
    pha
    phx
    jsr LoadResourceHandle
    pla
    ply
    plx
    sta ReferenceHigh,s
    tya
    sta ResultLow,s
    pla
    pla
    phx
    rts

    ;; The reference is the handle.
    IsHandle:
    plx
    lda HandleLow,s
    sta ReferenceHigh,s
    lda ReferenceLow,s
    sta ResultLow,s
    pla
    pla
    phx
    clc
    rts
.endproc
