; retrocore: style=strict
;; TOS: TREES OF OBJECTS
;;
;; Trees of objects, <ScreenObject>: they are drawn, looked for and put in order here. The number of an object is its
;; place in its tree's memory, and object 0 is the root. An object's place is relative to that of the object that
;; contains it.

.if TOS_VERSION < $102

;; Has a program's routine draw an object of the kind <ObjectKind::OWN_DRAWING>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the address of its <Rectangle> on the
;;   screen, that of its <OwnDrawing>, and the state before and now, two words
;; Out: d0 = what the routine answers: the bits of the state that still have to be shown
;; Uses: d1-d2, a0-a2
.proc CallOwnDrawing
    .enum Frame
        LOCALS = -$22
        REQUEST = -$1E
        TREE = 8
        OBJECT = $C
        AREA = $E
        DETAILS = $12
        OLD_STATE = $16
        NEW_STATE = $18
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::TREE,a6],[Frame::REQUEST,a6]
    move.w [Frame::OBJECT,a6],[Frame::REQUEST + DrawingRequest::OBJECT,a6]
    move.w [Frame::OLD_STATE,a6],[Frame::REQUEST + DrawingRequest::OLD_STATE,a6]
    move.w [Frame::NEW_STATE,a6],[Frame::REQUEST + DrawingRequest::NEW_STATE,a6]
    move.l a6,[a7]
    addi.l #Frame::REQUEST + DrawingRequest::AREA,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::REQUEST + DrawingRequest::CLIP,[a7]
    CallGem GetDrawingArea
    movea.l [Frame::DETAILS,a6],a0
    addq.l #4,a0
    move.l [a0],[Frame::REQUEST + DrawingRequest::ARGUMENT,a6]
    move.l a6,[a7]
    addi.l #Frame::REQUEST,[a7]
    movea.l [Frame::DETAILS,a6],a0
    move.l [a0],-[a7]
    CallGem CallWithRequest
    addq.l #4,a7
    ReturnGem 0
.endproc

.else

;; Has a program's routine draw an object of the kind <ObjectKind::OWN_DRAWING>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the address of its <Rectangle> on the
;;   screen, that of its <OwnDrawing>, and the state before and now, two words
;; Out: d0 = what the routine answers: the bits of the state that still have to be shown
;; Uses: d1-d2, a0-a2
.proc CallOwnDrawing
    .enum Frame
        LOCALS = -$22
        REQUEST = -$1E
        TREE = 8
        OBJECT = $C
        AREA = $E
        DETAILS = $12
        OLD_STATE = $16
        NEW_STATE = $18
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::TREE,a6],[Frame::REQUEST,a6]
    move.w [Frame::OBJECT,a6],[Frame::REQUEST + DrawingRequest::OBJECT,a6]
    move.l [Frame::OLD_STATE,a6],[Frame::REQUEST + DrawingRequest::OLD_STATE,a6]
    pea [Frame::REQUEST + DrawingRequest::AREA,a6]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    pea [Frame::REQUEST + DrawingRequest::CLIP,a6]
    CallGem GetDrawingArea
    movea.l [Frame::DETAILS,a6],a0
    move.l [OwnDrawing::ARGUMENT,a0],[Frame::REQUEST + DrawingRequest::ARGUMENT,a6]
    pea [Frame::REQUEST,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.l [a0],-[a7]
    CallGem CallWithRequest
    adda.w #20,a7
    ReturnGem 0
.endproc

.endif

.if TOS_VERSION < $102

;; Draws one object, without what it contains. <DrawObjects> has it called for each.
;; In: a7 = the stack, with the return address, the tree, the object, and its place on the screen, the column and the
;;   line, three words
;; Uses: d0-d2, a0-a2
.proc DrawObject
    .enum Frame
        LOCALS = -$30
        NEEDED_AREA = -$30
        AREA = -$28
        LETTER = -$20
        INSIDE_BORDER = -$1E
        TEXT_Y = -$1C
        TEXT_X = -$1A
        DETAILS = -$18
        FLAGS = -$14
        COUNT = -$12
        KIND = -$10
        STATE = -$E
        BORDER = -$C
        MODE = -$A
        FILL_COLOR = -8
        PATTERN = -6
        TEXT_COLOR = -4
        BORDER_COLOR = -2
        TREE = 8
        OBJECT = $C
        X = $E
        Y = $10
    .endenum
    ; D4: the top. D5: the left. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::X,a6],d5
    move.w [Frame::Y,a6],d4
    lea [Frame::AREA,a6],a5
    move.l a6,[a7]
    addi.l #Frame::BORDER,[a7]
    move.l a5,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FLAGS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::STATE,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DETAILS,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem TakeObjectDetails
    adda.l #$1A,a7

    ; A hidden object isn't drawn, nor one with -1 for its details.
    move.b d0,[Frame::LETTER,a6]
    btst #7,[Frame::FLAGS + 1,a6]
    bne.w Return
    cmpi.l #$FFFFFFFF,[Frame::DETAILS,a6]
    beq.w Return
    move.w d5,[a5]
    move.w d4,[2,a5]

    ; An object that is outside of the area for drawing is left out. Its shadow or its second frame can lie outside of
    ; the object.
    tst.w [ClipWidth]
    beq PrepareColors
    tst.w [ClipHeight]
    beq PrepareColors
    move.l a6,[a7]
    addi.l #Frame::NEEDED_AREA,[a7]
    move.l a5,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    btst #4,[Frame::STATE + 1,a6]
    beq TestBorder
    move.w #$FFFD,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEEDED_AREA,[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    bra TestIfInClip
    TestBorder:
    tst.w [Frame::BORDER,a6]
    bge MakeDistance
    move.w [Frame::BORDER,a6],d0
    muls #3,d0
    move.w d0,[a7]
    bra WidenByBorder
    MakeDistance:
    move.w [Frame::BORDER,a6],d0
    muls #$FFFD,d0
    move.w d0,[a7]
    WidenByBorder:
    move.l a6,-[a7]
    addi.l #Frame::NEEDED_AREA,[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    TestIfInClip:
    move.l a6,[a7]
    addi.l #Frame::NEEDED_AREA,[a7]
    CallGem IsInClip
    tst.w d0
    beq.w Return
    PrepareColors:
    cmpi.w #ObjectKind::LABEL,[Frame::KIND,a6]
    beq.w TestIfLabel
    tst.w [Frame::BORDER,a6]
    bge TakeInnerBorder
    clr.w d0
    bra SetInsideBorder
    TakeInnerBorder:
    move.w [Frame::BORDER,a6],d0
    SetInsideBorder:
    move.w d0,[Frame::INSIDE_BORDER,a6]
    move.w #REPLACE_MODE,[Frame::MODE,a6]
    move.w #1,[Frame::TEXT_COLOR,a6]
    move.w [Frame::KIND,a6],d0
    bra TestIfText

    ; A text has its colors in its <EditedText>, which is copied.
    TakeText:
    move.w #$1C,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #FieldDetails,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::MODE,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILL_COLOR,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PATTERN,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TEXT_COLOR,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BORDER_COLOR,[a7]
    move.w [FieldDetails + EditedText::COLOR],-[a7]
    CallGem SplitColors
    adda.l #$12,a7
    bra ChooseShape
    TestIfText:
    cmp.w #ObjectKind::TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::BOXED_TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::FORM_TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::BOXED_FORM_TEXT,d0
    beq TakeText

    ; The kinds with a box: first the border and the inside are drawn. All others have none.
    ChooseShape:
    move.w [Frame::KIND,a6],d0
    bra.w JumpToShape

    ; These have their colors in the low word of the details.
    PlainBox:
    move.l a6,[a7]
    addi.l #Frame::MODE,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILL_COLOR,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PATTERN,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TEXT_COLOR,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BORDER_COLOR,[a7]
    move.l [Frame::DETAILS,a6],d0
    move.w d0,-[a7]
    CallGem SplitColors
    adda.l #$12,a7

    ; A button has none, but a black border and a white inside.
    TestButton:
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne DrawBox
    move.w #1,[Frame::BORDER_COLOR,a6]
    clr.w [Frame::PATTERN,a6]
    clr.w [Frame::FILL_COLOR,a6]
    DrawBox:
    tst.w [Frame::BORDER,a6]
    beq FillInside
    move.w [Frame::BORDER_COLOR,a6],[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [Frame::BORDER,a6],[a7]
    move.w [6,a5],-[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    CallGem DrawFrame
    addq.l #8,a7
    FillInside:
    cmpi.w #ObjectKind::FRAME,[Frame::KIND,a6]
    beq BoxDone
    move.w [Frame::INSIDE_BORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    move.l a5,[a7]
    move.w [Frame::PATTERN,a6],-[a7]
    move.w [Frame::FILL_COLOR,a6],-[a7]
    CallGem FillArea
    addq.l #4,a7
    move.w [Frame::INSIDE_BORDER,a6],d0
    neg.w d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    BoxDone:
    bra DrawContent
    bra DrawContent
    JumpToShape:
    sub.w #ObjectKind::BOX,d0
    cmp.w #ObjectKind::BOXED_FORM_TEXT - ObjectKind::BOX,d0
    bhi DrawContent
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ShapeRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Then comes what is in the box.
    DrawContent:
    move.w [Frame::TEXT_COLOR,a6],[a7]
    move.w [Frame::MODE,a6],-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [Frame::KIND,a6],d0
    bra.w JumpToContent

    ; A field's text goes into its template.
    FormText:
    move.l [FieldDetails],[a7]
    move.l #GemData + GemMemory::FIELD_TEXT,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l [FieldDetails + EditedText::TEMPLATE],[a7]
    move.l #GemData + GemMemory::FIELD_TEMPLATE,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #GemData + GemMemory::FIELD_LINE,[a7]
    move.l #GemData + GemMemory::FIELD_TEMPLATE,-[a7]
    move.l #GemData + GemMemory::FIELD_TEXT,-[a7]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem FillTemplate
    adda.l #$A,a7

    ; A letter of a box is drawn as a text in the middle, in the normal font.
    BoxedLetter:
    move.l #GemData + GemMemory::FIELD_LINE,[FieldDetails]
    cmpi.w #ObjectKind::BOXED_LETTER,[Frame::KIND,a6]
    bne PlainText
    move.b [Frame::LETTER,a6],[GemData + GemMemory::FIELD_LINE]
    clr.b [GemData + GemMemory::FIELD_LINE + 1]
    move.w #2,[FieldDetails + EditedText::ALIGN]
    move.w #NORMAL_FONT,[FieldDetails + EditedText::FONT]
    PlainText:
    move.w [Frame::INSIDE_BORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    move.w [Frame::MODE,a6],[a7]
    move.l a5,-[a7]
    move.l [FieldDetails],-[a7]
    move.w [FieldDetails + EditedText::FONT],-[a7]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem DrawTextIn
    adda.l #$C,a7
    move.w [Frame::INSIDE_BORDER,a6],d0
    neg.w d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    bra.w TestIfLabel
    DrawPicture:
    move.w #$E,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #GadgetPicture,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    clr.w [a7]
    move.w [GadgetPicture + PictureDetails::COLOR],-[a7]
    move.w #TRANSPARENT_MODE,-[a7]
    move.w [GadgetPicture + PictureDetails::HEIGHT],-[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],d0
    asl.w #3,d0
    move.w d0,-[a7]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    clr.l -[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],-[a7]
    move.w [GadgetPicture + PictureDetails::Y],-[a7]
    move.w [GadgetPicture + PictureDetails::X],-[a7]
    move.l [GadgetPicture],-[a7]
    CallGem CopyPixels
    adda.l #$1C,a7
    bra.w TestIfLabel
    DrawIconObject:
    move.w #$22,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #IconToDraw,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [a5],d0
    add.w d0,[IconToDraw + IconDetails::AREA]
    move.w [2,a5],d0
    add.w d0,[IconToDraw + IconDetails::AREA + Rectangle::Y]
    move.w [a5],d0
    add.w d0,[IconToDraw + IconDetails::LABEL_AREA]
    move.w [2,a5],d0
    add.w d0,[IconToDraw + IconDetails::LABEL_AREA + Rectangle::Y]
    move.l #IconToDraw + IconDetails::LABEL_AREA,[a7]
    move.l #IconToDraw + IconDetails::AREA,-[a7]
    move.w [IconToDraw + IconDetails::LETTER_Y],-[a7]
    move.w [IconToDraw + IconDetails::LETTER_X],-[a7]
    move.w [IconToDraw + IconDetails::LETTER],-[a7]
    move.l [IconToDraw + IconDetails::LABEL],-[a7]
    move.l [IconToDraw + IconDetails::PICTURE],-[a7]
    move.l [IconToDraw],-[a7]
    move.w [Frame::STATE,a6],-[a7]
    CallGem DrawIcon
    adda.l #$18,a7

    ; <DrawIcon> has already shown the selection.
    andi.w #~ObjectState::SELECTED & $FFFF,[Frame::STATE,a6]
    bra TestIfLabel

    ; The program's routine draws it, and its answer is the state that remains to be shown.
    OwnDrawingObject:
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::STATE,a6],-[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem CallOwnDrawing
    adda.l #$10,a7
    move.w d0,[Frame::STATE,a6]
    bra TestIfLabel
    JumpToContent:
    sub.w #ObjectKind::TEXT,d0
    cmp.w #ObjectKind::ICON - ObjectKind::TEXT,d0
    bhi TestIfLabel
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ContentRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The kinds with a text and no <EditedText> have it drawn in black over the box, and a button in its middle.
    TestIfLabel:
    cmpi.w #ObjectKind::LABEL,[Frame::KIND,a6]
    beq DrawLabel
    cmpi.w #ObjectKind::TITLE,[Frame::KIND,a6]
    beq DrawLabel
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne.w ShowState
    DrawLabel:
    move.l [Frame::DETAILS,a6],[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #4,a7
    move.w d0,[Frame::COUNT,a6]
    tst.w [Frame::COUNT,a6]
    beq ShowState
    move.w #1,[a7]
    move.w #2,-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [6,a5],d0
    sub.w [LetterHeight],d0
    ext.l d0
    divs #2,d0
    add.w [2,a5],d0
    move.w d0,[Frame::TEXT_Y,a6]
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne AtLeft
    move.w [4,a5],d0
    move.w [Frame::COUNT,a6],d1
    muls [LetterWidth],d1
    sub.w d1,d0
    ext.l d0
    divs #2,d0
    add.w [a5],d0
    move.w d0,[Frame::TEXT_X,a6]
    bra DrawLabelText
    AtLeft:
    move.w [a5],[Frame::TEXT_X,a6]
    DrawLabelText:
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::TEXT_Y,a6],-[a7]
    move.w [Frame::TEXT_X,a6],-[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7

    ; At last the bits of the state are shown.
    ShowState:
    tst.w [Frame::STATE,a6]
    beq.w Return
    btst #4,[Frame::STATE + 1,a6]
    beq TakeInside

    ; The second frame is a black line, 3 pixels outside, and two white ones inside of that.
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w #1,[a7]
    move.w [6,a5],-[a7]
    addq.w #6,[a7]
    move.w [4,a5],-[a7]
    addq.w #6,[a7]
    move.w [2,a5],-[a7]
    subq.w #3,[a7]
    move.w [a5],-[a7]
    subq.w #3,[a7]
    CallGem DrawFrame
    addq.l #8,a7
    clr.w [a7]
    move.w #1,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w #2,[a7]
    move.w [6,a5],-[a7]
    addq.w #4,[a7]
    move.w [4,a5],-[a7]
    addq.w #4,[a7]
    move.w [2,a5],-[a7]
    subq.w #2,[a7]
    move.w [a5],-[a7]
    subq.w #2,[a7]
    CallGem DrawFrame
    addq.l #8,a7

    ; What follows is inside of a border that lies inside.
    TakeInside:
    tst.w [Frame::BORDER,a6]
    ble BorderOutside
    move.w [Frame::BORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    bra TestShadow
    BorderOutside:
    move.w [Frame::BORDER,a6],d0
    neg.w d0
    move.w d0,[Frame::BORDER,a6]
    TestShadow:
    btst #5,[Frame::STATE + 1,a6]
    beq.w TestCheck
    tst.w [Frame::BORDER,a6]
    beq.w TestCheck

    ; The shadow has the border's color and is twice as thick: a strip below, and one at the right. Without a border
    ; there is none.
    move.w [Frame::BORDER_COLOR,a6],[a7]
    move.w #VDI_FILL_COLOR,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    move.w d0,[a7]
    move.w [4,a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w [2,a5],-[a7]
    move.w [6,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    CallGem FillWithPattern
    adda.l #$C,a7
    move.w [Frame::BORDER,a6],d0
    muls #3,d0
    move.w d0,[a7]
    move.w [6,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    move.w d0,-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w [4,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    CallGem FillWithPattern
    adda.l #$C,a7
    TestCheck:
    btst #2,[Frame::STATE + 1,a6]
    beq TestCross
    move.w #1,[a7]
    move.w #2,-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w #CHECK_MARK,[VdiWords]
    move.w #1,[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    addq.w #2,[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7
    TestCross:
    btst #1,[Frame::STATE + 1,a6]
    beq TestDisabled

    ; The cross is white.
    clr.w [a7]
    move.w #2,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [2,a5],[a7]
    move.w [6,a5],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [a5],-[a7]
    move.w [4,a5],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    CallGem DrawStraightLine
    addq.l #6,a7
    move.w [2,a5],[a7]
    move.w [a5],-[a7]
    move.w [4,a5],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [2,a5],-[a7]
    move.w [6,a5],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [a5],-[a7]
    CallGem DrawStraightLine
    addq.l #6,a7
    TestDisabled:
    btst #3,[Frame::STATE + 1,a6]
    beq TestSelected
    clr.w [a7]
    move.w #VDI_FILL_COLOR,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w [6,a5],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #4,-[a7]
    move.w #2,-[a7]
    move.w #2,-[a7]
    CallGem FillWithPattern
    adda.l #$C,a7
    TestSelected:
    btst #0,[Frame::STATE + 1,a6]
    beq Return
    move.w [6,a5],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #7,-[a7]
    move.w #1,-[a7]
    move.w #3,-[a7]
    CallGem FillWithPattern
    adda.l #$C,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.else

;; Draws one object, without what it contains. <DrawObjects> has it called for each.
;; In: a7 = the stack, with the return address, the tree, the object, and its place on the screen, the column and the
;;   line, three words
;; Uses: d0-d2, a0-a2
.proc DrawObject
    .enum Frame
        LOCALS = -$30
        NEEDED_AREA = -$30
        AREA = -$28
        LETTER = -$20
        INSIDE_BORDER = -$1E
        TEXT_Y = -$1C
        TEXT_X = -$1A
        DETAILS = -$18
        FLAGS = -$14
        COUNT = -$12
        KIND = -$10
        STATE = -$E
        BORDER = -$C
        MODE = -$A
        FILL_COLOR = -8
        PATTERN = -6
        TEXT_COLOR = -4
        BORDER_COLOR = -2
        TREE = 8
        OBJECT = $C
        X = $E
        Y = $10
    .endenum
    ; D4: the top. D5: the left. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::X,a6],d5
    move.w [Frame::Y,a6],d4
    lea [Frame::AREA,a6],a5
    pea [Frame::BORDER,a6]
    move.l a5,-[a7]
    pea [Frame::FLAGS,a6]
    pea [Frame::KIND,a6]
    pea [Frame::STATE,a6]
    pea [Frame::DETAILS,a6]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem TakeObjectDetails
    DropArguments $1E

    ; A hidden object isn't drawn, nor one with -1 for its details.
    move.b d0,[Frame::LETTER,a6]
    btst #7,[Frame::FLAGS + 1,a6] ; <ObjectFlag::HIDDEN>
    bne.w Return
    cmpi.l #$FFFFFFFF,[Frame::DETAILS,a6]
    beq.w Return
    move.w d5,[a5]
    move.w d4,[Rectangle::Y,a5]

    ; An object that is outside of the area for drawing is left out. Its shadow or its second frame can lie outside of
    ; the object.
    tst.w [ClipWidth]
    beq PrepareColors
    tst.w [ClipHeight]
    beq PrepareColors
    pea [Frame::NEEDED_AREA,a6]
    pea [a5]
    CallGem CopyRectangle
    .if TOS_VERSION >= $200
    move.w #-3,d0
    .else
    moveq #-3,d0
    .endif
    btst #4,[Frame::STATE + 1,a6] ; <ObjectState::OUTLINED>
    bne TestArea
    move.w [Frame::BORDER,a6],d1
    bge MakeDistance
    .if TOS_VERSION >= $200
    move.w #3,d0
    .else
    moveq #3,d0
    .endif
    MakeDistance:
    muls d1,d0
    TestArea:
    move.w d0,[a7]
    pea [Frame::NEEDED_AREA,a6]
    CallGem ShrinkRectangle
    pea [Frame::NEEDED_AREA,a6]
    CallGem IsInClip
    adda.w #16,a7
    tst.w d0
    beq.w Return
    PrepareColors:
    cmpi.w #ObjectKind::LABEL,[Frame::KIND,a6]
    beq.w TestIfLabel
    move.w [Frame::BORDER,a6],d0
    bge SetInsideBorder
    clr.w d0
    SetInsideBorder:
    move.w d0,[Frame::INSIDE_BORDER,a6]
    move.w #REPLACE_MODE,[Frame::MODE,a6]
    move.w #1,[Frame::TEXT_COLOR,a6]
    move.w [Frame::KIND,a6],d0
    bra TestIfText

    ; A text has its colors in its <EditedText>, which is copied.
    TakeText:
    move.w #28,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #FieldDetails,-[a7]
    CallGem CopyBytesDown
    pea [Frame::MODE,a6]
    pea [Frame::FILL_COLOR,a6]
    pea [Frame::PATTERN,a6]
    pea [Frame::TEXT_COLOR,a6]
    pea [Frame::BORDER_COLOR,a6]
    move.w [FieldDetails + EditedText::COLOR],-[a7]
    CallGem SplitColors
    DropArguments $1E
    bra ChooseShape
    TestIfText:
    cmp.w #ObjectKind::TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::BOXED_TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::FORM_TEXT,d0
    beq TakeText
    cmp.w #ObjectKind::BOXED_FORM_TEXT,d0
    beq TakeText

    ; The kinds with a box: first the border and the inside are drawn. All others have none.
    ChooseShape:
    move.w [Frame::KIND,a6],d0
    bra.w JumpToShape

    ; These have their colors in the low word of the details.
    PlainBox:
    pea [Frame::MODE,a6]
    pea [Frame::FILL_COLOR,a6]
    pea [Frame::PATTERN,a6]
    pea [Frame::TEXT_COLOR,a6]
    pea [Frame::BORDER_COLOR,a6]
    move.l [Frame::DETAILS,a6],d0
    move.w d0,-[a7]
    CallGem SplitColors
    DropArguments $16

    ; A button has none, but a black border and a white inside.
    TestButton:
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne DrawBox
    move.w #1,[Frame::BORDER_COLOR,a6]
    clr.l [Frame::FILL_COLOR,a6]
    DrawBox:
    tst.w [Frame::BORDER,a6]
    beq FillInside
    move.w [Frame::BORDER_COLOR,a6],[a7]
    move.l #REPLACE_MODE,-[a7]
    CallGem SetColors
    move.w [Frame::BORDER,a6],[a7]
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    CallGem DrawFrame
    adda.w #12,a7
    FillInside:
    cmpi.w #ObjectKind::FRAME,[Frame::KIND,a6]
    beq BoxDone
    move.w [Frame::INSIDE_BORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    move.l a5,[a7]
    move.l [Frame::FILL_COLOR,a6],-[a7]
    CallGem FillArea
    move.w [Frame::INSIDE_BORDER,a6],d0
    neg.w d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    adda.w #12,a7
    BoxDone:
    bra DrawContent
    JumpToShape:
    sub.w #ObjectKind::BOX,d0
    cmp.w #ObjectKind::BOXED_FORM_TEXT - ObjectKind::BOX,d0
    bhi DrawContent
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ShapeRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Then comes what is in the box.
    DrawContent:
    move.w [Frame::TEXT_COLOR,a6],[a7]
    move.w [Frame::MODE,a6],-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [Frame::KIND,a6],d0
    bra.w JumpToContent

    ; A field's text goes into its template.
    FormText:
    move.l [FieldDetails],[a7]
    move.l #GemData + GemMemory::FIELD_TEXT,-[a7]
    CallGem CopyText
    move.l [FieldDetails + EditedText::TEMPLATE],[a7]
    move.l #GemData + GemMemory::FIELD_TEMPLATE,-[a7]
    CallGem CopyText
    move.l #GemData + GemMemory::FIELD_LINE,[a7]
    move.l #GemData + GemMemory::FIELD_TEMPLATE,-[a7]
    move.l #GemData + GemMemory::FIELD_TEXT,-[a7]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallNear FillTemplate
    DropArguments $12

    ; A letter of a box is drawn as a text in the middle, in the normal font.
    BoxedLetter:
    move.l #GemData + GemMemory::FIELD_LINE,[FieldDetails]
    cmpi.w #ObjectKind::BOXED_LETTER,[Frame::KIND,a6]
    bne PlainText
    move.b [Frame::LETTER,a6],[GemData + GemMemory::FIELD_LINE]
    clr.b [GemData + GemMemory::FIELD_LINE + 1]
    move.w #2,[FieldDetails + EditedText::ALIGN]
    move.w #NORMAL_FONT,[FieldDetails + EditedText::FONT]
    PlainText:
    move.w [Frame::INSIDE_BORDER,a6],[a7]
    pea [a5]
    CallGem ShrinkRectangle
    move.w [Frame::MODE,a6],[a7]
    pea [a5]
    move.l [FieldDetails],-[a7]
    move.w [FieldDetails + EditedText::FONT],-[a7]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem DrawTextIn
    move.w [Frame::INSIDE_BORDER,a6],d0
    neg.w d0
    move.w d0,[a7]
    pea [a5]
    CallGem ShrinkRectangle
    DropArguments $14
    bra.w TestIfLabel
    DrawPicture:
    move.w #14,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #GadgetPicture,-[a7]
    CallGem CopyBytesDown
    clr.w [a7]
    move.w [GadgetPicture + PictureDetails::COLOR],-[a7]
    move.w #TRANSPARENT_MODE,-[a7]
    move.w [GadgetPicture + PictureDetails::HEIGHT],-[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],d0
    asl.w #3,d0
    move.w d0,-[a7]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    move.l [a5],-[a7]
    clr.l -[a7]
    move.w [GadgetPicture + PictureDetails::WIDTH_BYTES],-[a7]
    move.l [GadgetPicture + PictureDetails::X],-[a7]
    move.l [GadgetPicture],-[a7]
    CallGem CopyPixels
    DropArguments $24
    bra.w TestIfLabel
    DrawIconObject:
    move.w #34,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l #IconToDraw,-[a7]
    CallGem CopyBytesDown

    ; The places of the picture and of the name are relative to the object.
    move.l [a5],d0
    add.l d0,[IconToDraw + IconDetails::AREA]
    add.l d0,[IconToDraw + IconDetails::LABEL_AREA]
    move.l #IconToDraw + IconDetails::LABEL_AREA,[a7]
    move.l #IconToDraw + IconDetails::AREA,-[a7]
    move.w [IconToDraw + IconDetails::LETTER_Y],-[a7]
    move.l [IconToDraw + IconDetails::LETTER],-[a7]
    move.l [IconToDraw + IconDetails::LABEL],-[a7]
    move.l [IconToDraw + IconDetails::PICTURE],-[a7]
    move.l [IconToDraw],-[a7]
    move.w [Frame::STATE,a6],-[a7]
    CallGem DrawIcon
    DropArguments $20

    ; <DrawIcon> has already shown the selection.
    andi.w #~ObjectState::SELECTED & $FFFF,[Frame::STATE,a6]
    bra TestIfLabel

    ; The program's routine draws it, and its answer is the state that remains to be shown.
    OwnDrawingObject:
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::STATE,a6],-[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    pea [a5]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear CallOwnDrawing
    DropArguments $10
    move.w d0,[Frame::STATE,a6]
    bra TestIfLabel
    JumpToContent:
    sub.w #ObjectKind::TEXT,d0
    cmp.w #ObjectKind::ICON - ObjectKind::TEXT,d0
    bhi TestIfLabel
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ContentRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The kinds with a text and no <EditedText> have it drawn in black over the box, and a button in its middle.
    TestIfLabel:
    cmpi.w #ObjectKind::LABEL,[Frame::KIND,a6]
    beq DrawLabel
    cmpi.w #ObjectKind::TITLE,[Frame::KIND,a6]
    beq DrawLabel
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne.w ShowState
    DrawLabel:
    move.l [Frame::DETAILS,a6],[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #4,a7
    move.w d0,[Frame::COUNT,a6]
    tst.w [Frame::COUNT,a6]
    beq ShowState
    move.w #1,[a7]
    move.l #1 << 16 | TRANSPARENT_MODE,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [Rectangle::HEIGHT,a5],d0
    sub.w [LetterHeight],d0
    ext.l d0
    divs #2,d0
    add.w [Rectangle::Y,a5],d0
    move.w d0,[Frame::TEXT_Y,a6]
    cmpi.w #ObjectKind::BUTTON,[Frame::KIND,a6]
    bne AtLeft
    move.w [Rectangle::WIDTH,a5],d0
    move.w [Frame::COUNT,a6],d1
    muls [LetterWidth],d1
    sub.w d1,d0
    ext.l d0
    divs #2,d0
    add.w [a5],d0
    move.w d0,[Frame::TEXT_X,a6]
    bra DrawLabelText
    AtLeft:
    move.w [a5],[Frame::TEXT_X,a6]
    DrawLabelText:
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::TEXT_Y,a6],-[a7]
    move.w [Frame::TEXT_X,a6],-[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7

    ; At last the bits of the state are shown.
    ShowState:
    tst.w [Frame::STATE,a6]
    beq.w Return
    btst #4,[Frame::STATE + 1,a6] ; <ObjectState::OUTLINED>
    beq TakeInside

    ; The second frame is a black line, 3 pixels outside, and two white ones inside of that.
    move.w #1,[a7]
    move.l #REPLACE_MODE,-[a7]
    CallGem SetColors
    move.w #1,[a7]
    move.l [Rectangle::WIDTH,a5],-[a7]
    addi.l #6 << 16 | 6,[a7]
    move.l [a5],-[a7]
    subi.l #3 << 16 | 3,[a7]
    CallGem DrawFrame
    clr.w [a7]
    move.l #REPLACE_MODE,-[a7]
    CallGem SetColors
    move.w #2,[a7]
    move.l [Rectangle::WIDTH,a5],-[a7]
    addi.l #4 << 16 | 4,[a7]
    move.l [a5],-[a7]
    subi.l #2 << 16 | 2,[a7]
    CallGem DrawFrame
    adda.w #24,a7

    ; What follows is inside of a border that lies inside.
    TakeInside:
    tst.w [Frame::BORDER,a6]
    ble BorderOutside
    move.w [Frame::BORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    bra TestShadow
    BorderOutside:
    neg.w [Frame::BORDER,a6]
    TestShadow:
    btst #5,[Frame::STATE + 1,a6] ; <ObjectState::SHADOWED>
    .if TOS_VERSION = $205
    beq TestCheck
    .else
    BranchOver beq, TestCheck
    .endif
    tst.w [Frame::BORDER,a6]
    beq TestCheck

    ; The shadow has the border's color and is twice as thick: a strip below, and one at the right. Without a border
    ; there is none.
    move.w [Frame::BORDER_COLOR,a6],[a7]
    move.w #VDI_FILL_COLOR,-[a7]
    CallGem CallVdiWithWord
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    move.w d0,[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [Rectangle::HEIGHT,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    clr.w -[a7]
    move.l #REPLACE_MODE << 16 | FillKind::SOLID,-[a7]
    CallGem FillWithPattern
    move.w [Frame::BORDER,a6],d0
    muls #3,d0
    move.w d0,[a7]
    move.w [Rectangle::HEIGHT,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    move.w d0,-[a7]
    move.l [a5],-[a7]
    move.w [Rectangle::WIDTH,a5],d0
    add.w d0,[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    clr.w -[a7]
    move.l #REPLACE_MODE << 16 | FillKind::SOLID,-[a7]
    CallGem FillWithPattern
    adda.w #26,a7
    TestCheck:
    btst #2,[Frame::STATE + 1,a6] ; <ObjectState::CHECKED>
    beq TestCross
    move.w #1,[a7]
    move.l #1 << 16 | TRANSPARENT_MODE,-[a7]
    CallGem SetColors
    move.w #CHECK_MARK,[VdiWords]
    move.w #1,[a7]
    move.l [a5],-[a7]
    addi.l #2 << 16,[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt
    adda.w #10,a7
    TestCross:
    btst #1,[Frame::STATE + 1,a6] ; <ObjectState::CROSSED>
    beq TestDisabled

    ; The cross is white.
    clr.w [a7]
    move.l #TRANSPARENT_MODE,-[a7]
    CallGem SetColors
    move.l [a5],-[a7]
    move.l [Rectangle::WIDTH,a5],d0
    sub.l #1 << 16 | 1,d0
    add.l d0,[a7]
    move.l [a5],-[a7]
    CallGem DrawStraightLine
    move.w [Rectangle::Y,a5],[a7]
    move.l [a5],d1
    move.l [Rectangle::WIDTH,a5],d0
    sub.l #1 << 16 | 1,d0
    add.l d0,d1
    swap d1
    move.l d1,-[a7]
    move.w [a5],-[a7]
    CallGem DrawStraightLine
    adda.w #18,a7
    TestDisabled:
    btst #3,[Frame::STATE + 1,a6] ; <ObjectState::DISABLED>
    beq TestSelected

    ; White dots make it pale.
    move.l #VDI_FILL_COLOR << 16 | 0,-[a7]
    CallGem CallVdiWithWord
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    move.w #4,-[a7]
    move.l #TRANSPARENT_MODE << 16 | FillKind::PATTERN,-[a7]
    CallGem FillWithPattern
    DropArguments $12
    TestSelected:
    btst #0,[Frame::STATE + 1,a6] ; <ObjectState::SELECTED>
    beq Return

    ; The inside is inverted.
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    move.w #7,-[a7]
    move.l #INVERT_MODE << 16 | FillKind::SOLID,-[a7]
    CallGem FillWithPattern
    DropArguments $E
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.endif

.if TOS_VERSION < $102

;; Draws an object and what it contains: the AES's `objc_draw`.
;; In: a7 = the stack, with the return address, the tree, the object, and how many levels below it are drawn as well,
;;   two words
;; Uses: d0-d2, a0-a2
.proc DrawObjects
    .enum Frame
        LOCALS = -8
        Y = -8
        X = -6
        PARENT = -4
        END = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
    .endenum
    ; D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.l a6,[a7]
    subq.l #-Frame::END,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #6,a7
    move.w d0,[Frame::PARENT,a6]
    cmpi.w #$FFFF,[Frame::PARENT,a6]
    beq AtRoot
    move.l a6,[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l d7,-[a7]
    CallGem FindObjectPlace
    adda.l #$A,a7
    bra DrawThem
    AtRoot:
    clr.w d0
    move.w d0,[Frame::Y,a6]
    move.w d0,[Frame::X,a6]
    DrawThem:
    CallGem HideMouse
    move.w [Frame::DEPTH,a6],[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l #DrawObject,-[a7]
    move.w [Frame::END,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem VisitObjects
    adda.l #$10,a7
    CallGem ShowMouse
    ReturnGem SAVED_D7
.endproc

.else

;; Draws an object and what it contains: the AES's `objc_draw`.
;; In: a7 = the stack, with the return address, the tree, the object, and how many levels below it are drawn as well,
;;   two words
;; Uses: d0-d2, a0-a2
.proc DrawObjects
    .enum Frame
        LOCALS = -8
        Y = -8
        X = -6
        PARENT = -4
        END = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
    .endenum
    ; D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l [Frame::TREE,a6],d7

    ; It ends with the object that follows this one, or for the root with -1.
    movea.l d7,a0
    move.w [Frame::OBJECT,a6],d1
    bne GetNext
    move.w #-1,[Frame::END,a6]
    bra GetPlace
    GetNext:
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],[Frame::END,a6]
    GetPlace:
    move.w [Frame::OBJECT,a6],[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #4,a7
    move.w d0,[Frame::PARENT,a6]
    cmp.w #-1,d0
    beq AtRoot
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w [Frame::PARENT,a6],-[a7]
    move.l d7,-[a7]
    CallNear FindObjectPlace, FindObjectPlace2
    DropArguments $E
    bra DrawThem
    AtRoot:
    clr.l [Frame::Y,a6]
    DrawThem:
    CallGem HideMouse
    move.w [Frame::DEPTH,a6],[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l #DrawObject,-[a7]
    move.w [Frame::END,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem VisitObjects
    DropArguments $10
    CallGem ShowMouse
    ReturnGem SAVED_D7
.endproc

.endif

.if TOS_VERSION < $102

;; Finds the object that is at a place of the screen: the AES's `objc_find`. Of objects that lie over each other it is
;; the last one, which is drawn on top.
;; In: a7 = the stack, with the return address, the tree, the object to start from, how many levels below it are looked
;;   at, and the column and the line, four words
;; Out: d0 = the object, or -1 for none
;; Uses: d1-d2, a0-a2
.proc FindObject
    .enum Frame
        LOCALS = -$1E
        FLAGS = -$1E
        LAST = -$1C
        PARENT = -$1A
        PARENT_AREA = -$18
        AREA = -$10
        FOR_NEXT = -8
        IS_DONE = -6
        WENT_IN = -4
        FOUND = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
        PLACE = $10
    .endenum
    ; D7: the tree. D6: the object. D5: the levels that are left. A5: the object's rectangle on the screen.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::DEPTH,a6],d5
    lea [Frame::AREA,a6],a5
    move.w #$FFFF,[Frame::FOUND,a6]
    tst.w d6
    bne GetParentArea
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a6,-[a7]
    addi.l #Frame::PARENT_AREA,[a7]
    CallGem MakeRectangle
    adda.l #$A,a7
    bra StartLooking
    GetParentArea:
    move.l a6,[a7]
    subq.l #-Frame::FOR_NEXT,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #6,a7
    move.w d0,[Frame::PARENT,a6]
    move.l a6,[a7]
    addi.l #Frame::PARENT_AREA,[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea
    addq.l #6,a7
    StartLooking:
    clr.w [Frame::IS_DONE,a6]
    clr.w [Frame::WENT_IN,a6]
    bra.w TestIfDone
    LookAtObject:
    move.l a5,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectPlace
    addq.l #6,a7
    move.w [Frame::PARENT_AREA,a6],d0
    add.w d0,[a5]
    move.w [Frame::PARENT_AREA + Rectangle::Y,a6],d0
    add.w d0,[2,a5]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w [a0],[Frame::FLAGS,a6]
    move.l a5,[a7]
    move.w [Frame::PLACE + 2,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq NotInObject
    btst #7,[Frame::FLAGS + 1,a6]
    bne NotInObject

    ; The place is in this object. When it contains others, they are looked at from the last to the first.
    move.w d6,[Frame::FOUND,a6]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w [a0],[Frame::LAST,a6]
    cmpi.w #$FFFF,[Frame::LAST,a6]
    beq FoundIt
    tst.w d5
    beq FoundIt
    move.w [Frame::LAST,a6],d6
    subq.w #1,d5
    move.w [a5],[Frame::PARENT_AREA,a6]
    move.w [2,a5],[Frame::PARENT_AREA + Rectangle::Y,a6]
    move.w #1,[Frame::WENT_IN,a6]
    bra InObjectDone
    FoundIt:
    move.w #1,[Frame::IS_DONE,a6]
    InObjectDone:
    bra TestIfDone

    ; It isn't, so the one before is looked at, but only among those in the object that was found.
    NotInObject:
    tst.w [Frame::WENT_IN,a6]
    beq NoOther
    cmpi.w #$FFFF,[Frame::FOUND,a6]
    beq NoOther
    move.w d6,[a7]
    move.w [Frame::FOUND,a6],-[a7]
    move.l d7,-[a7]
    CallGem FindObjectBefore
    addq.l #6,a7
    move.w d0,d6
    cmp.w #$FFFF,d6
    bne TookObjectBefore
    move.w #1,[Frame::IS_DONE,a6]
    TookObjectBefore:
    bra TestIfDone
    NoOther:
    move.w #1,[Frame::IS_DONE,a6]
    TestIfDone:
    tst.w [Frame::IS_DONE,a6]
    beq.w LookAtObject
    move.w [Frame::FOUND,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.else

;; Finds the object that is at a place of the screen: the AES's `objc_find`. Of objects that lie over each other it is
;; the last one, which is drawn on top.
;; In: a7 = the stack, with the return address, the tree, the object to start from, how many levels below it are looked
;;   at, and the column and the line, four words
;; Out: d0 = the object, or -1 for none
;; Uses: d1-d2, a0-a2
.proc FindObject
    .enum Frame
        LOCALS = -$1C
        FLAGS = -$1C
        LAST = -$1A
        PARENT = -$18
        PARENT_AREA = -$16
        AREA = -$E
        IS_DONE = -6
        WENT_IN = -4
        FOUND = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
        PLACE = $10
    .endenum
    ; D7: the tree. D6: the object. D5: the levels that are left. A5: the object's rectangle on the screen.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::DEPTH,a6],d5
    lea [Frame::AREA,a6],a5
    move.w #-1,[Frame::FOUND,a6]
    tst.w d6
    bne GetParentArea
    clr.l -[a7]
    clr.l -[a7]
    pea [Frame::PARENT_AREA,a6]
    CallGem MakeRectangle
    DropArguments $C
    bra StartLooking
    GetParentArea:
    move.w d6,[a7]
    move.l d7,-[a7]
    CallGem FindParent
    move.w d0,[Frame::PARENT,a6]
    pea [Frame::PARENT_AREA,a6]
    move.w [Frame::PARENT,a6],-[a7]
    move.l d7,-[a7]
    CallNear GetObjectArea
    adda.w #14,a7
    StartLooking:
    clr.l [Frame::IS_DONE,a6]
    bra.w TestIfDone
    LookAtObject:
    move.l a5,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear GetObjectPlace
    addq.l #6,a7
    move.w [Frame::PARENT_AREA,a6],d0
    add.w d0,[a5]
    move.w [Frame::PARENT_AREA + Rectangle::Y,a6],d0
    add.w d0,[Rectangle::Y,a5]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w [a0],[Frame::FLAGS,a6]
    move.l a5,[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq NotInObject
    btst #7,[Frame::FLAGS + 1,a6] ; <ObjectFlag::HIDDEN>
    bne NotInObject

    ; The place is in this object. When it contains others, they are looked at from the last to the first.
    move.w d6,[Frame::FOUND,a6]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w [a0],[Frame::LAST,a6]
    cmpi.w #-1,[Frame::LAST,a6]
    beq FoundIt
    tst.w d5
    beq FoundIt
    move.w [Frame::LAST,a6],d6
    subq.w #1,d5
    move.w [a5],[Frame::PARENT_AREA,a6]
    move.w [Rectangle::Y,a5],[Frame::PARENT_AREA + Rectangle::Y,a6]
    move.w #1,[Frame::WENT_IN,a6]
    bra GoOn
    FoundIt:
    move.w #1,[Frame::IS_DONE,a6]
    GoOn:
    bra TestIfDone

    ; It isn't, so the one before is looked at, but only among those in the object that was found.
    NotInObject:
    tst.w [Frame::WENT_IN,a6]
    beq NoOther
    cmpi.w #-1,[Frame::FOUND,a6]
    beq NoOther
    move.w d6,[a7]
    move.w [Frame::FOUND,a6],-[a7]
    move.l d7,-[a7]
    CallNear FindObjectBefore
    addq.l #6,a7
    move.w d0,d6
    cmp.w #-1,d6
    bne GoOn2
    move.w #1,[Frame::IS_DONE,a6]
    GoOn2:
    bra TestIfDone
    NoOther:
    move.w #1,[Frame::IS_DONE,a6]
    TestIfDone:
    tst.w [Frame::IS_DONE,a6]
    beq.w LookAtObject
    move.w [Frame::FOUND,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.endif

;; Puts an object into another one, behind those that are in it: the AES's `objc_add`. With a -1 for one of the two it
;; does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
.proc AddObject
    .enum Frame
        TREE = 8
        PARENT = $C
        OBJECT = $E
    .endenum
    ; D3: the last link. D4: the last. D5: the object. D6: the parent. D7: the tree.
    link a6,#0
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::PARENT,a6],d6
    move.w [Frame::OBJECT,a6],d5
    cmp.w #-1,d6
    beq Return
    cmp.w #-1,d5
    beq Return
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d6,[a0]
    move.l d7,d3
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d3
    addq.l #ScreenObject::LAST,d3
    movea.l d3,a0
    move.w [a0],d4
    cmp.w #-1,d4
    bne LinkLast
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w d5,[a0]
    bra SetLast
    LinkLast:
    movea.l d7,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d5,[a0]
    SetLast:
    movea.l d3,a0
    move.w d5,[a0]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Takes an object out of the one that contains it: the AES's `objc_delete`. The root can't be taken out.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Uses: d0-d2, a0-a2
.proc RemoveObject
    .enum Frame
        LOCALS = -4
        NEXT = -4
        BEFORE = -2
        TREE = 8
        OBJECT = $C
    .endenum
    ; D3: the first link. D4: the last link. D5: the parent. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    tst.w d6
    beq IsRoot
    .if TOS_VERSION < $102
    move.l a6,[a7]
    subq.l #4,[a7]
    move.w d6,-[a7]
    .else
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],[Frame::NEXT,a6]
    move.w d6,[a7]
    .endif
    move.l d7,-[a7]
    CallGem FindParent
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,d5
    bra TestIfFirst
    IsRoot:
    bra Return
    TestIfFirst:
    move.l d7,d3
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d3
    addq.l #2,d3
    movea.l d3,a0
    cmp.w [a0],d6
    bne LinkAround

    ; It is the first one, and maybe also the last.
    move.l d7,d4
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d4
    addq.l #4,d4
    movea.l d4,a0
    cmp.w [a0],d6
    bne SetFirst
    move.w #-1,[Frame::NEXT,a6]
    movea.l d4,a0
    move.w #-1,[a0]
    SetFirst:
    movea.l d3,a0
    move.w [Frame::NEXT,a6],[a0]
    bra Return
    LinkAround:
    move.w d6,[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallNear FindObjectBefore
    addq.l #6,a7
    move.w d0,[Frame::BEFORE,a6]
    movea.l d7,a0
    move.w [Frame::BEFORE,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::NEXT,a6],[a0]
    move.l d7,d4
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d4
    addq.l #4,d4
    movea.l d4,a0
    cmp.w [a0],d6
    bne Return
    movea.l d4,a0
    move.w [Frame::BEFORE,a6],[a0]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Moves an object to another place among those in the same object: the AES's `objc_order`. An object that is alone
;; there gets lost: the one that contains it no longer has a last one.
;; In: a7 = the stack, with the return address, the tree, the object, and its new place, 0 for the first and -1 for the
;;   last, two words
;; Uses: d0-d2, a0-a2
.proc ReorderObject
    .enum Frame
        LOCALS = -$A
        RECORD = -$A
        NEXT = -6
        COUNT = -4
        BEFORE = -2
        TREE = 8
        OBJECT = $C
        PLACE = $E
    .endenum
    ; D3: the link. D4: the first link. D5: the parent. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    tst.w d6
    beq IsRoot
    move.l a6,[a7]
    subq.l #-Frame::NEXT,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #6,a7
    move.w d0,d5
    bra TakeOut
    IsRoot:
    bra.w Return
    TakeOut:
    move.w d6,[a7]
    move.l d7,-[a7]
    CallGem RemoveObject
    addq.l #4,a7
    move.l d7,d4
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d4
    addq.l #ScreenObject::FIRST,d4
    movea.l d4,a0
    move.w [a0],[Frame::BEFORE,a6]
    move.l d7,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[Frame::RECORD,a6]
    tst.w [Frame::PLACE,a6]
    bne TestIfLast
    movea.l [Frame::RECORD,a6],a0
    move.w [Frame::BEFORE,a6],[a0]
    movea.l d4,a0
    move.w d6,[a0]
    bra TestIfNewLast
    TestIfLast:
    cmpi.w #$FFFF,[Frame::PLACE,a6]
    bne CountPlaces
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w [a0],[Frame::BEFORE,a6]
    bra LinkBehind
    CountPlaces:
    move.w #1,[Frame::COUNT,a6]
    bra TestIfThere
    NextPlace:
    movea.l d7,a0
    move.w [Frame::BEFORE,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],[Frame::BEFORE,a6]
    addq.w #1,[Frame::COUNT,a6]
    TestIfThere:
    move.w [Frame::COUNT,a6],d0
    cmp.w [Frame::PLACE,a6],d0
    blt NextPlace
    LinkBehind:
    move.l d7,d3
    move.w [Frame::BEFORE,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d3
    movea.l [Frame::RECORD,a6],a0
    movea.l d3,a1
    move.w [a1],[a0]
    movea.l d3,a0
    move.w d6,[a0]
    TestIfNewLast:
    movea.l [Frame::RECORD,a6],a0
    cmp.w [a0],d5
    bne Return
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w d6,[a0]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.else

;; Moves an object to another place among those in the same object: the AES's `objc_order`. An object that is alone
;; there gets lost: the one that contains it no longer has a last one.
;; In: a7 = the stack, with the return address, the tree, the object, and its new place, 0 for the first and -1 for the
;;   last, two words
;; Uses: d0-d2, a0-a2
.proc ReorderObject
    .enum Frame
        LOCALS = -8
        RECORD = -8
        COUNT = -4
        BEFORE = -2
        TREE = 8
        OBJECT = $C
        PLACE = $E
    .endenum
    ; D3: the link. D4: the first link. D5: the parent. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    tst.w d6
    beq IsRoot
    move.w d6,[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #4,a7
    move.w d0,d5
    bra TakeOut
    IsRoot:
    bra.w Return
    TakeOut:
    move.w d6,[a7]
    move.l d7,-[a7]
    CallNear RemoveObject, RemoveObject2
    addq.l #4,a7
    move.l d7,d4
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d4
    addq.l #ScreenObject::FIRST,d4
    movea.l d4,a0
    move.w [a0],[Frame::BEFORE,a6]
    move.l d7,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[Frame::RECORD,a6]
    tst.w [Frame::PLACE,a6]
    bne TestIfLast
    movea.l [Frame::RECORD,a6],a0
    move.w [Frame::BEFORE,a6],[a0]
    movea.l d4,a0
    move.w d6,[a0]
    bra TestIfNewLast
    TestIfLast:
    cmpi.w #-1,[Frame::PLACE,a6]
    bne CountPlaces
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w [a0],[Frame::BEFORE,a6]
    bra LinkBehind
    CountPlaces:
    move.w #1,[Frame::COUNT,a6]
    bra TestIfThere
    NextPlace:
    movea.l d7,a0
    move.w [Frame::BEFORE,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],[Frame::BEFORE,a6]
    addq.w #1,[Frame::COUNT,a6]
    TestIfThere:
    move.w [Frame::COUNT,a6],d0
    cmp.w [Frame::PLACE,a6],d0
    blt NextPlace
    LinkBehind:
    move.l d7,d3
    move.w [Frame::BEFORE,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l d0,d3
    movea.l [Frame::RECORD,a6],a0
    movea.l d3,a1
    move.w [a1],[a0]
    movea.l d3,a0
    move.w d6,[a0]
    TestIfNewLast:
    movea.l [Frame::RECORD,a6],a0
    cmp.w [a0],d5
    bne Return
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w d6,[a0]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.endif

.if TOS_VERSION < $102

;; Gives an object a new state, and draws it when asked to: the AES's `objc_change`. Nothing happens when it has that
;; state already or its details are -1.
;;
;; When it becomes selected or no longer is, its inside is only inverted, and what else has changed isn't shown. Icons
;; are drawn as a whole, and so are objects with a routine of their own, which draws them.
;; In: a7 = the stack, with the return address, the tree, the object, the new state, <ObjectState>, and 1 to draw it or
;;   0 not to, three words
;; Uses: d0-d2, a0-a2
.proc ChangeObject
    .enum Frame
        LOCALS = -$14
        DETAILS = -$14
        OLD_STATE = -$10
        AREA = -$E
        BORDER = -6
        KIND = -4
        FLAGS = -2
        TREE = 8
        OBJECT = $C
        STATE = $E
        DRAWS = $10
    .endenum
    ; D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    lea [Frame::AREA,a6],a5
    move.l a6,[a7]
    subq.l #-Frame::BORDER,[a7]
    move.l a5,-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FLAGS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::OLD_STATE,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DETAILS,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem TakeObjectDetails
    adda.l #$1A,a7
    move.w [Frame::OLD_STATE,a6],d0
    cmp.w [Frame::STATE,a6],d0
    beq.w Return
    cmpi.l #$FFFFFFFF,[Frame::DETAILS,a6]
    beq.w Return
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #$A,a0
    move.w [Frame::STATE,a6],[a0]
    tst.w [Frame::DRAWS,a6]
    beq.w Return
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindObjectPlace
    adda.l #$A,a7
    CallGem HideMouse
    tst.w [Frame::BORDER,a6]
    bge TakeBorder
    clr.w d0
    bra SetBorder
    TakeBorder:
    move.w [Frame::BORDER,a6],d0
    SetBorder:
    move.w d0,[Frame::BORDER,a6]

    ; The program's routine draws all of its object.
    cmpi.w #ObjectKind::OWN_DRAWING,[Frame::KIND,a6]
    bne TestIfInverted
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::OLD_STATE,a6],-[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem CallOwnDrawing
    adda.l #$10,a7
    clr.w [Frame::DRAWS,a6]
    bra TestIfDrawn
    TestIfInverted:
    cmpi.w #ObjectKind::ICON,[Frame::KIND,a6]
    beq TestIfDrawn
    move.w [Frame::STATE,a6],d0
    move.w [Frame::OLD_STATE,a6],d1
    eor.w d1,d0
    and.w #ObjectState::SELECTED,d0
    beq TestIfDrawn
    move.w [6,a5],[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    sub.w d0,[a7]
    move.w [4,a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    sub.w d0,[a7]
    move.w [2,a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    add.w d0,[a7]
    move.w #7,-[a7]
    move.w #1,-[a7]
    move.w #3,-[a7]
    CallGem FillWithPattern
    adda.l #$C,a7
    clr.w [Frame::DRAWS,a6]

    ; An icon is drawn anew, and so is each object that has changed in another way.
    TestIfDrawn:
    tst.w [Frame::DRAWS,a6]
    beq ShowMouseAgain
    move.w [2,a5],[a7]
    move.w [a5],-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem DrawObject
    addq.l #8,a7
    ShowMouseAgain:
    CallGem ShowMouse
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.else

;; Gives an object a new state, and draws it when asked to: the AES's `objc_change`. Nothing happens when it has that
;; state already or its details are -1.
;;
;; When it becomes selected or no longer is, its inside is only inverted, and what else has changed isn't shown. Icons
;; are drawn as a whole, and so are objects with a routine of their own, which draws them.
;; In: a7 = the stack, with the return address, the tree, the object, the new state, <ObjectState>, and 1 to draw it or
;;   0 not to, three words
;; Uses: d0-d2, a0-a2
.proc ChangeObject
    .enum Frame
        LOCALS = -$14
        DETAILS = -$14
        OLD_STATE = -$10
        AREA = -$E
        BORDER = -6
        KIND = -4
        FLAGS = -2
        TREE = 8
        OBJECT = $C
        STATE = $E
        DRAWS = $10
    .endenum
    ; D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    lea [Frame::AREA,a6],a5
    pea [Frame::BORDER,a6]
    pea [a5]
    pea [Frame::FLAGS,a6]
    pea [Frame::KIND,a6]
    pea [Frame::OLD_STATE,a6]
    pea [Frame::DETAILS,a6]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem TakeObjectDetails
    DropArguments $1E
    clr.w d0
    move.w [Frame::OLD_STATE,a6],d0
    cmp.w [Frame::STATE,a6],d0
    beq.w Return
    cmpi.l #$FFFFFFFF,[Frame::DETAILS,a6]
    beq.w Return
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    AddOffset ScreenObject::STATE, a0
    move.w [Frame::STATE,a6],[a0]
    tst.w [Frame::DRAWS,a6]
    beq.w Return
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear FindObjectPlace, FindObjectPlace2
    DropArguments $A
    CallGem HideMouse
    tst.w [Frame::BORDER,a6]
    bge TakeBorder
    clr.w d0
    bra SetBorder
    TakeBorder:
    move.w [Frame::BORDER,a6],d0
    SetBorder:
    move.w d0,[Frame::BORDER,a6]

    ; The program's routine draws all of its object.
    cmpi.w #ObjectKind::OWN_DRAWING,[Frame::KIND,a6]
    bne TestIfInverted
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::OLD_STATE,a6],-[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear CallOwnDrawing
    DropArguments $10
    clr.w [Frame::DRAWS,a6]
    bra TestIfDrawn
    TestIfInverted:
    cmpi.w #ObjectKind::ICON,[Frame::KIND,a6]
    beq TestIfDrawn
    clr.w d0
    move.w [Frame::STATE,a6],d0
    clr.w d1
    move.w [Frame::OLD_STATE,a6],d1
    eor.w d1,d0
    and.w #ObjectState::SELECTED,d0
    beq TestIfDrawn
    move.w [Rectangle::HEIGHT,a5],[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    sub.w d0,[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    sub.w d0,[a7]
    move.l [a5],-[a7]
    move.w [Frame::BORDER,a6],d0
    swap d0
    move.w [Frame::BORDER,a6],d0
    add.l d0,[a7]
    move.w #7,-[a7]
    move.l #INVERT_MODE << 16 | FillKind::SOLID,-[a7]
    CallGem FillWithPattern
    DropArguments $C
    clr.w [Frame::DRAWS,a6]

    ; An icon is drawn anew, and so is each object that has changed in another way.
    TestIfDrawn:
    tst.w [Frame::DRAWS,a6]
    beq ShowMouseAgain
    move.l [a5],-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear DrawObject
    adda.w #10,a7
    ShowMouseAgain:
    CallGem ShowMouse
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.endif

;; Tells an object's state and its flags.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for the flags,
;;   <ObjectFlag>, a word
;; Out: d0 = the state, <ObjectState>
;; Uses: d1-d2, a0-a2
.proc GetObjectState
    .enum Frame
        TREE = 8
        OBJECT = $C
        FLAGS_ANSWER = $E
    .endenum
    link a6,#-4
    movea.l [Frame::FLAGS_ANSWER,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    addq.l #ScreenObject::FLAGS,d1
    movea.l d1,a1
    move.w [a1],[a0]
    LoadOffset ScreenObject::STATE, a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    move.w [0,a0,d1.l],d0
    ReturnGem 0
.endproc

;; Tells where an object is on the screen.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc GetObjectArea
    .enum Frame
        TREE = 8
        OBJECT = $C
        ANSWER = $E
    .endenum
    ; D6: the object. D7: the tree.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::ANSWER,a6],a5
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear FindObjectPlace, FindObjectPlace2
    DropArguments $A
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    AddOffset ScreenObject::WIDTH, a0
    move.w [a0],[Rectangle::WIDTH,a5]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    AddOffset ScreenObject::HEIGHT, a0
    move.w [a0],[Rectangle::HEIGHT,a5]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc GetObjectPlace
    .enum Frame
        TREE = 8
        OBJECT = $C
        ANSWER = $E
    .endenum
    link a6,#-4
    move.w #4,[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    move.l [Frame::ANSWER,a6],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Sets an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address of a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc SetObjectPlace
    .enum Frame
        TREE = 8
        OBJECT = $C
        AREA = $E
    .endenum
    link a6,#-4
    move.w #4,[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Tells an object's place on the screen: the AES's `objc_offset`. It adds up the places of all objects that contain it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the column and the
;;   line
;; Uses: d0-d2, a0-a2
.proc FindObjectPlace
    .enum Frame
        TREE = 8
        OBJECT = $C
        X_ANSWER = $E
        Y_ANSWER = $12
    .endenum
    ; D6: the object. D7: the tree.
    .if TOS_VERSION < $102
    link a6,#-2
    .else
    link a6,#0
    .endif
    movem.l d5-d7/a4-a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::X_ANSWER,a6],a5
    movea.l [Frame::Y_ANSWER,a6],a4
    clr.w d0
    move.w d0,[a4]
    move.w d0,[a5]
    AddPlace:
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    AddOffset ScreenObject::X, a0
    move.w [a0],d0
    add.w d0,[a5]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    AddOffset ScreenObject::Y, a0
    move.w [a0],d0
    add.w d0,[a4]
    .if TOS_VERSION < $102
    move.l a6,[a7]
    subq.l #2,[a7]
    move.w d6,-[a7]
    .else
    move.w d6,[a7]
    .endif
    move.l d7,-[a7]
    CallGem FindParent
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,d6
    cmp.w #-1,d6
    bne AddPlace
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the object that is in front of another one in the same object. When the other one isn't in it, this doesn't
;; end.
;; In: a7 = the stack, with the return address, the tree, the object that contains them, and the other one, two words
;; Out: d0 = the object, or -1 when the other one is the first
;; Uses: d1-d2, a0-a2
.proc FindObjectBefore
    .enum Frame
        TREE = 8
        PARENT = $C
        OBJECT = $E
    .endenum
    ; D3: the before. D4: the next one. D6: the object. D7: the tree.
    link a6,#0
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l d7,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],d3
    cmp.w d6,d3
    beq IsFirst
    bra GoOn
    GetNext:
    movea.l d7,a0
    move.w d3,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d4
    cmp.w d6,d4
    beq FoundIt
    move.w d4,d3
    bra GoOn
    FoundIt:
    move.w d3,d0
    bra Return
    GoOn:
    bra GetNext
    bra Return
    IsFirst:
    .if TOS_VERSION = $205
    move.w #-1,d0
    .else
    moveq #-1,d0
    .endif
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc
