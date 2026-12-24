; retrocore: style=strict
;; TOS 1.00: THE AES'S DRAWING
;;
;; What the AES of TOS 1.00 draws objects, windows and icons with, by calls of the VDI. The routines do what those of
;; Tos.Graphics.asm do in the later versions. They remember what was set last, in <LineColorNow> and the variables like
;; it, and leave out the calls that would change nothing. Only the fill color is set every time. All of them draw within
;; the rectangle of <SetDrawingArea>. Tos.asm describes the system as a whole.

;; Moves the four sides of a rectangle inwards, or with a number below 0 outwards.
.proc ShrinkRectangle
    .enum Frame
        AREA = 8
        DISTANCE = $C
    .endenum
    ; A5: the area. D7: the distance.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    move.w [Frame::DISTANCE,a6],d7
    add.w d7,[a5]
    add.w d7,[Rectangle::Y,a5]
    move.w d7,d0
    asl.w #1,d0
    sub.w d0,[Rectangle::WIDTH,a5]
    move.w d7,d0
    asl.w #1,d0
    sub.w d0,[Rectangle::HEIGHT,a5]
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Fills a rectangle with a color and a pattern, which replace what was there.
;; In: a7 = the stack, with the return address, the color and the pattern, 0 to 7, which are words, and the address of a
;;   <Rectangle>
.proc FillArea
    .enum Frame
        COLOR = 8
        PATTERN = $A
        AREA = $C
    .endenum
    ; A5: the area. D6: the fill kind. D7: the pattern.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::PATTERN,a6],d7
    movea.l [Frame::AREA,a6],a5

    ; The pattern 0 is none, and 7 the full color.
    moveq #FillKind::PATTERN,d6
    tst.w d7
    bne TestFull
    clr.w d6
    bra SetColor
    TestFull:
    cmp.w #7,d7
    bne SetColor
    moveq #FillKind::SOLID,d6
    SetColor:
    move.w [Frame::COLOR,a6],[a7]
    move.w #VDI_FILL_COLOR,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w [Rectangle::HEIGHT,a5],[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    move.w #REPLACE_MODE,-[a7]
    CallGem FillWithPattern
    adda.l #12,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Finds where a text goes in a rectangle, and cuts it to the rectangle's width. It leaves the text's words in
;; <VdiWords> for <DrawLettersAt>.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; the width and the height of the room; and the address of a <Rectangle>, which has
;;   the room's place and size
;; Out: d0 = the characters that fit, 0 for none or another font; the <Rectangle> has the text's place and size
.proc PlaceText
    .enum Frame
        LOCALS = -2
        COUNT = -2
        ALIGN = 8
        FONT = $A
        TEXT = $C
        WIDTH = $10
        HEIGHT = $12
        PLACE = $14
    .endenum
    ; A5: the place. D6: the height. D7: the width.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::WIDTH,a6],d7
    move.w [Frame::HEIGHT,a6],d6
    movea.l [Frame::PLACE,a6],a5
    move.l a6,[a7]
    subq.l #-Frame::COUNT,[a7]
    move.l a5,-[a7]
    addq.l #6,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w [Frame::FONT,a6],-[a7]
    CallGem FitText
    adda.l #14,a7

    ; A text that is lower than the room goes into its middle.
    sub.w [Rectangle::HEIGHT,a5],d6
    tst.w d6
    ble TestWidth
    move.w d6,d0
    addq.w #1,d0
    ext.l d0
    divs #2,d0
    add.w d0,[Rectangle::Y,a5]

    ; A text that is narrower than the room goes where <EditedText::ALIGN> says.
    TestWidth:
    sub.w [Rectangle::WIDTH,a5],d7
    tst.w d7
    ble Return
    move.w [Frame::ALIGN,a6],d0
    bra TestAlign
    ToMiddle:
    move.w d7,d0
    addq.w #1,d0
    ext.l d0
    divs #2,d0
    add.w d0,[a5]
    bra Return
    ToRight:
    add.w d7,[a5]
    bra Return
    TestAlign:
    cmp.w #1,d0
    beq ToRight
    cmp.w #2,d0
    beq ToMiddle
    Return:
    move.w [Frame::COUNT,a6],d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws a text in a rectangle.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; and that of a <Rectangle>
.proc DrawTextIn
    .enum Frame
        LOCALS = -$E
        PLACE = -$A
        COUNT = -2
        ALIGN = 8
        FONT = $A
        TEXT = $C
        ROOM = $10
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.l [Frame::ROOM,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.w [Frame::PLACE + Rectangle::HEIGHT,a6],-[a7]
    move.w [Frame::PLACE + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w [Frame::FONT,a6],-[a7]
    move.w [Frame::ALIGN,a6],-[a7]
    CallGem PlaceText
    adda.l #12,a7
    move.w d0,[Frame::COUNT,a6]
    tst.w [Frame::COUNT,a6]
    ble Return
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::PLACE + Rectangle::Y,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.w [Frame::FONT,a6],-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7
    Return:
    ReturnGem 0
.endproc

;; Takes the word with the colors of an object apart. From the highest bits down it has the border's color, 4 bits, the
;; text's, 4 bits, a bit for text that replaces its background, the pattern, 3 bits, and the color inside, 4 bits.
.proc SplitColors
    .enum Frame
        COLORS = 8
        BORDER = $A
        TEXT = $E
        PATTERN = $12
        INNER = $16
        MODE = $1A
    .endenum
    ; D7: the colors.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::COLORS,a6],d7
    movea.l [Frame::PATTERN,a6],a5
    movea.l [Frame::MODE,a6],a4
    move.w d7,d0
    lsr.w #8,d0
    and.w #$FF,d0
    asr.w #4,d0
    and.w #$F,d0
    movea.l [Frame::BORDER,a6],a1
    move.w d0,[a1]
    move.w d7,d0
    lsr.w #8,d0
    and.w #$FF,d0
    and.w #$F,d0
    movea.l [Frame::TEXT,a6],a1
    move.w d0,[a1]
    move.w d7,d0
    and.w #$FF,d0
    asr.w #4,d0
    and.w #$F,d0
    move.w d0,[a5]
    btst #3,[1,a5]
    beq Replaces
    andi.w #7,[a5]
    move.w #1,[a4]
    bra TakeInner
    Replaces:
    move.w #2,[a4]
    TakeInner:
    move.w d7,d0
    and.w #$FF,d0
    and.w #$F,d0
    movea.l [Frame::INNER,a6],a1
    move.w d0,[a1]
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws an icon: its mask in the color of the background, its picture in the other color, its letter, and its name in a
;; box of the background's color. For a selected icon the two colors are exchanged.
;;
;; With <ObjectState::WITHOUT_MASK> in the state, when the background's color is 0, the mask and the box are left out.
;; In: a7 = the stack, with the return address; the state, <ObjectState>, a word; the addresses of the mask, the picture
;;   and the name; <IconDetails::LETTER>, <IconDetails::LETTER_X> and <IconDetails::LETTER_Y>; and the addresses of two
;;   rectangles, those of the picture and of the name
.proc DrawIcon
    .enum Frame
        STATE = 8
        MASK = $A
        PICTURE = $E
        TEXT = $12
        LETTER = $16
        LETTER_X = $18
        LETTER_Y = $1A
        PICTURE_AREA = $1C
        TEXT_AREA = $20
    .endenum
    ; A4: the text area. A5: the picture area. D3: the kept. D4: the mask color. D5: the color. D6: the letter. D7: the
    ; state.
    link a6,#0
    movem.l d2-d7/a4-a5,-[a7]
    move.w [Frame::STATE,a6],d7
    move.w [Frame::LETTER,a6],d6
    movea.l [Frame::PICTURE_AREA,a6],a5
    movea.l [Frame::TEXT_AREA,a6],a4
    move.w d6,d5
    moveq #$C,d0
    asr.w d0,d5
    and.w #$F,d5
    move.w d6,d4
    asr.w #8,d4
    and.w #$F,d4
    and.w #$FF,d6
    btst #0,d7
    beq TestOutline
    move.w d5,d3
    move.w d4,d5
    move.w d3,d4
    TestOutline:
    btst #6,d7
    beq DrawMask
    tst.w d4
    beq DrawPicture
    DrawMask:
    move.w d5,[a7]
    move.w d4,-[a7]
    move.w #2,-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    clr.l -[a7]
    move.w [Rectangle::WIDTH,a5],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::MASK,a6],-[a7]
    CallGem CopyPixels
    adda.l #28,a7
    move.l a4,[a7]
    move.w #7,-[a7]
    move.w d4,-[a7]
    CallGem FillArea
    addq.l #4,a7
    DrawPicture:
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w #2,-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    clr.l -[a7]
    move.w [Rectangle::WIDTH,a5],d0
    ext.l d0
    divs #8,d0
    move.w d0,-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PICTURE,a6],-[a7]
    CallGem CopyPixels
    adda.l #28,a7
    move.w d5,[a7]
    move.w #2,-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    tst.w d6
    beq DrawName
    move.w d6,[VdiWords]
    move.w #1,[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [Frame::LETTER_Y,a6],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    move.w [Frame::LETTER_X,a6],d0
    add.w d0,[a7]
    move.w #5,-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7
    DrawName:
    move.w #2,[a7]
    move.l a4,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w #5,-[a7]
    move.w #2,-[a7]
    CallGem DrawTextIn
    adda.l #12,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the frame of a rectangle, as many pixels thick as it is told: to the inside, or for a number below 0 to the
;; outside, and then with one more on the rectangle's edge. 0 draws nothing.
;; In: a7 = the stack, with the return address, a <Rectangle>, and the thickness, a word
.proc DrawFrame
    .enum Frame
        LOCALS = -$10
        COPY = -$10
        AREA = -8
        X = 8
        Y = $A
        WIDTH = $C
        HEIGHT = $E
        THICKNESS = $10
    .endenum
    ; D7: the thickness.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w [Frame::THICKNESS,a6],d7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    tst.w d7
    beq Return
    tst.w d7
    bge HideTheMouse
    subq.w #1,d7
    HideTheMouse:
    CallGem HideMouse
    NextFrame:
    tst.w d7
    ble StepInwards
    moveq #-1,d0
    bra DrawIt
    StepInwards:
    moveq #1,d0
    DrawIt:
    add.w d0,d7
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w d7,[a7]
    move.l a6,-[a7]
    addi.l #Frame::COPY,[a7]
    CallGem ShrinkRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    CallGem DrawEdge
    tst.w d7
    bne NextFrame
    CallGem ShowMouse
    Return:
    ReturnGem SAVED_D7
.endproc

;; Has drawing keep to a rectangle, or with a width or a height of 0 draw everywhere.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Out: d0 = 1
.proc SetDrawingArea
    .enum Frame
        AREA = 8
    .endenum
    ; A5: the corners.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #VdiPoints,a5
    move.l #ClipHeight,[a7]
    move.l #ClipWidth,-[a7]
    move.l #ClipY,-[a7]
    move.l #ClipX,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem SplitRectangle
    adda.l #16,a7
    tst.w [ClipWidth]
    beq Everywhere
    tst.w [ClipHeight]
    beq Everywhere
    move.w [ClipX],[a5]
    move.w [ClipY],[2,a5]
    move.w [ClipX],d0
    add.w [ClipWidth],d0
    subq.w #1,d0
    move.w d0,[4,a5]
    move.w [ClipY],d0
    add.w [ClipHeight],d0
    subq.w #1,d0
    move.w d0,[6,a5]
    move.l a5,[a7]
    move.w #1,-[a7]
    CallGem VdiClip
    addq.l #2,a7
    bra AnswerYes
    Everywhere:
    move.l a5,[a7]
    clr.w -[a7]
    CallGem VdiClip
    addq.l #2,a7
    AnswerYes:
    moveq #1,d0
    ReturnGem SAVED_A5
.endproc

;; Tells the rectangle that drawing keeps to.
;; In: a7 = the stack, with the return address and the address for a <Rectangle>
.proc GetDrawingArea
    .enum Frame
        AREA = 8
    .endenum
    link a6,#-4
    move.w [ClipHeight],[a7]
    move.w [ClipWidth],-[a7]
    move.w [ClipY],-[a7]
    move.w [ClipX],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    ReturnGem 0
.endproc

;; Whether some of a rectangle can be seen in the one of <SetDrawingArea>. One that ends just before its left or its top
;; edge counts as well.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Out: d0 = 1 when some of it can be seen or drawing goes everywhere, and otherwise 0
.proc IsInClip
    .enum Frame
        AREA = 8
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    tst.w [ClipWidth]
    beq AnswerYes
    tst.w [ClipHeight]
    beq AnswerYes
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    cmp.w [ClipY],d0
    bge TestLeft
    clr.w d0
    bra Return
    TestLeft:
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    cmp.w [ClipX],d0
    bge TestBottom
    clr.w d0
    bra Return
    TestBottom:
    move.w [ClipY],d0
    add.w [ClipHeight],d0
    cmp.w [Rectangle::Y,a5],d0
    bgt TestRight
    clr.w d0
    bra Return
    TestRight:
    move.w [ClipX],d0
    add.w [ClipWidth],d0
    cmp.w [a5],d0
    bgt AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Draws dotted lines from point to point, as the outline of an icon that is dragged.
;; In: a7 = the stack, with the return address; the column and the line that are added to each point, and the number of
;;   the points, which are words; and the address of the points
.proc DrawOutline
    .enum Frame
        X = 8
        Y = $A
        COUNT = $C
        POINTS = $E
    .endenum
    ; A5: the points. D5: the word index. D6: the index. D7: the count.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    movea.l [Frame::POINTS,a6],a5
    clr.w d6
    bra TestIndex
    NextPoint:
    move.w d6,d5
    asl.w #1,d5
    movea.w d5,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [Frame::X,a6],d0
    movea.w d5,a1
    adda.l a1,a1
    adda.l #VdiPoints,a1
    move.w d0,[a1]
    movea.w d5,a0
    addq.w #1,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [Frame::Y,a6],d0
    movea.w d5,a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l #VdiPoints,a1
    move.w d0,[a1]
    addq.w #1,d6
    TestIndex:
    cmp.w d7,d6
    blt NextPoint
    move.l #VdiPoints,[a7]
    move.w d7,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws a line.
;; In: a7 = the stack, with the return address and the line's two ends, four words
.proc DrawStraightLine
    .enum Frame
        CORNERS = 8
    .endenum
    link a6,#-$C
    CallGem HideMouse
    move.l a6,[a7]
    addq.l #Frame::CORNERS,[a7]
    move.w #2,-[a7]
    CallGem VdiPolyline
    addq.l #2,a7
    CallGem ShowMouse
    ReturnGem 0
.endproc

;; Sets the write mode, and the color for text or for lines, unless they are the ones that were set last.
;; In: a7 = the stack, with the return address; 1 for the color of text or 0 for that of lines; the write mode, and the
;;   color, all words
;; Uses: d0-d2, a0-a2
.proc SetColors
    .enum Frame
        IS_TEXT = 8
        MODE = $A
        COLOR = $C
    .endenum
    ; A5: the control. D5: the first word. D6: the color. D7: the mode.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::MODE,a6],d7
    move.w [Frame::COLOR,a6],d6
    movea.l #VdiControl,a5
    move.w [VdiWords],d5
    clr.w [ControlArray::INPUT_POINTS,a5]
    move.w #1,[ControlArray::INPUT_WORDS,a5]
    move.w [VdiHandle],[ControlArray::HANDLE,a5]
    cmp.w [WriteModeNow],d7
    beq TestText
    move.w #VDI_WRITE_MODE,[a5]
    move.w d7,d0
    move.w d0,[WriteModeNow]
    move.w d0,[VdiWords]
    jsr [RunVdiCall]
    TestText:
    clr.w [a5]
    tst.w [Frame::IS_TEXT,a6]
    beq TestLine
    cmp.w [TextColorNow],d6
    beq TextIsSet
    move.w #VDI_TEXT_COLOR,[a5]
    move.w d6,[TextColorNow]
    TextIsSet:
    bra SetColor
    TestLine:
    cmp.w [LineColorNow],d6
    beq SetColor
    move.w #VDI_LINE_COLOR,[a5]
    move.w d6,[LineColorNow]
    SetColor:
    tst.w [a5]
    beq Return
    move.w d6,[VdiWords]
    jsr [RunVdiCall]
    Return:
    move.w d5,[VdiWords]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Puts the corners of a rectangle into <VdiPoints>, as the five points of a line around it.
;; In: a7 = the stack, with the return address and the address of the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc SetOutlinePoints
    .enum Frame
        AREA = 8
    .endenum
    ; A4: the points. A5: the area.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l #VdiPoints,a4
    move.w [a5],[a4]
    move.w [Rectangle::Y,a5],[2,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[4,a4]
    move.w [Rectangle::Y,a5],[6,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[8,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[$A,a4]
    move.w [a5],[$C,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[$E,a4]
    move.w [a5],[$10,a4]
    move.w [Rectangle::Y,a5],[$12,a4]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Draws the outline of a rectangle, one pixel thick.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc DrawEdge
    .enum Frame
        AREA = 8
    .endenum
    link a6,#-4
    move.l [Frame::AREA,a6],[a7]
    CallGem SetOutlinePoints
    move.l #VdiPoints,[a7]
    move.w #5,-[a7]
    CallGem VdiPolyline
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Draws the outline of a rectangle with dotted lines.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc DrawDottedBox
    .enum Frame
        AREA = 8
    .endenum
    link a6,#-4
    move.l [Frame::AREA,a6],[a7]
    CallGem SetOutlinePoints
    move.l #VdiPoints,[a7]
    move.w #5,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Draws the four corners of a rectangle with dotted lines, each two boxes wide and high.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc DrawDottedCorners
    .enum Frame
        AREA = 8
    .endenum
    ; A4: the points. A5: the area. D6: the height. D7: the width.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l #VdiPoints,a4
    move.w [BoxWidth],d7
    asl.w #1,d7
    move.w [BoxHeight],d6
    asl.w #1,d6
    move.w [a5],[a4]

    ; The upper left corner.
    move.w d6,d0
    add.w [Rectangle::Y,a5],d0
    move.w d0,[2,a4]
    move.w [a5],[4,a4]
    move.w [Rectangle::Y,a5],[6,a4]
    move.w d7,d0
    add.w [a5],d0
    move.w d0,[8,a4]
    move.w [Rectangle::Y,a5],[$A,a4]
    move.l a4,[a7]
    move.w #3,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    sub.w d7,d0
    move.w d0,[a4]
    move.w [Rectangle::Y,a5],[2,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[4,a4]
    move.w [Rectangle::Y,a5],[6,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[8,a4]
    move.w d6,d0
    add.w [Rectangle::Y,a5],d0
    move.w d0,[$A,a4]
    move.l a4,[a7]
    move.w #3,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[a4]

    ; The lower right one.
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    sub.w d6,d0
    move.w d0,[2,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    subq.w #1,d0
    move.w d0,[4,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[6,a4]
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    sub.w d7,d0
    move.w d0,[8,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[$A,a4]
    move.l a4,[a7]
    move.w #3,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    move.w d7,d0

    ; The lower left one.
    add.w [a5],d0
    move.w d0,[a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[2,a4]
    move.w [a5],[4,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    subq.w #1,d0
    move.w d0,[6,a4]
    move.w [a5],[8,a4]
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    sub.w d6,d0
    move.w d0,[$A,a4]
    move.l a4,[a7]
    move.w #3,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Describes a picture in memory of one plane, or the screen.
;; In: a7 = the stack, with the return address; the address of a <MemoryForm>; the picture's address, or 0 for the
;;   screen; the bytes of its lines, and the number of the lines, which are words
.proc SetForm
    .enum Frame
        FORM = 8
        PICTURE = $C
        BYTES = $10
        HEIGHT = $12
    .endenum
    ; A5: the form. D6: the bytes. D7: the picture.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::FORM,a6],a5
    move.l [Frame::PICTURE,a6],d7
    move.w [Frame::BYTES,a6],d6
    tst.l d7
    bne DescribePicture
    move.w [GemLastColumn],d0
    addq.w #1,d0
    move.w d0,[MemoryForm::WIDTH,a5]
    move.w [MemoryForm::WIDTH,a5],d0
    ext.l d0
    divs #16,d0
    move.w d0,[MemoryForm::LINE_WORDS,a5]
    move.w [GemLastLine],d0
    addq.w #1,d0
    move.w d0,[MemoryForm::HEIGHT,a5]
    move.w [ScreenPlaneCount],[MemoryForm::PLANES,a5]
    bra SetAddress
    DescribePicture:
    move.w d6,d0
    ext.l d0
    divs #2,d0
    move.w d0,[MemoryForm::LINE_WORDS,a5]
    move.w d6,d0
    asl.w #3,d0
    move.w d0,[MemoryForm::WIDTH,a5]
    move.w [Frame::HEIGHT,a6],[MemoryForm::HEIGHT,a5]
    move.w #1,[MemoryForm::PLANES,a5]
    SetAddress:
    clr.w [MemoryForm::IS_STANDARD,a5]
    move.l d7,[a5]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Copies pixels between a picture and the screen, or on the screen.
;; In: a7 = the stack, with the return address; the source: its address, or 0 for the screen, the first column and line,
;;   and the bytes of its lines; the target in the same way; the width and the height; the way to combine them; and two
;;   words of colors, for the bits that are set and those that are 0. When the first color is -1, all planes are copied,
;;   and otherwise one plane is drawn in these colors.
.proc CopyPixels
    .enum Frame
        SOURCE = 8
        SOURCE_X = $C
        SOURCE_Y = $E
        SOURCE_BYTES = $10
        TARGET = $12
        TARGET_X = $16
        TARGET_Y = $18
        TARGET_BYTES = $1A
        WIDTH = $1C
        HEIGHT = $1E
        RULE = $20
        COLOR = $22
        BACKGROUND = $24
    .endenum
    ; A5: the corners. D3: the target y. D4: the target x. D5: the source bytes. D6: the source y. D7: the source x.
    link a6,#0
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::SOURCE_X,a6],d7
    move.w [Frame::SOURCE_Y,a6],d6
    move.w [Frame::SOURCE_BYTES,a6],d5
    move.w [Frame::TARGET_X,a6],d4
    move.w [Frame::TARGET_Y,a6],d3
    movea.l #VdiPoints,a5
    move.w [Frame::HEIGHT,a6],[a7]
    move.w d5,-[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    move.l #SourceForm,-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::TARGET_BYTES,a6],-[a7]
    move.l [Frame::TARGET,a6],-[a7]
    move.l #TargetForm,-[a7]
    CallGem SetForm
    adda.l #10,a7
    CallGem HideMouse
    move.w d7,[a5]
    move.w d6,[CopyCorners::SOURCE_TOP,a5]
    move.w d7,d0
    add.w [Frame::WIDTH,a6],d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_RIGHT,a5]
    move.w d6,d0
    add.w [Frame::HEIGHT,a6],d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_BOTTOM,a5]
    move.w d4,[CopyCorners::TARGET_LEFT,a5]
    move.w d3,[CopyCorners::TARGET_TOP,a5]
    move.w d4,d0
    add.w [Frame::WIDTH,a6],d0
    subq.w #1,d0
    move.w d0,[CopyCorners::TARGET_RIGHT,a5]
    move.w d3,d0
    add.w [Frame::HEIGHT,a6],d0
    subq.w #1,d0
    move.w d0,[CopyCorners::TARGET_BOTTOM,a5]
    cmpi.w #-1,[Frame::COLOR,a6]
    bne InTwoColors
    move.l #TargetForm,[a7]
    move.l #SourceForm,-[a7]
    move.l a5,-[a7]
    move.w [Frame::RULE,a6],-[a7]
    CallGem VdiCopyOpaque
    adda.l #10,a7
    bra ShowTheMouse
    InTwoColors:
    move.w [Frame::BACKGROUND,a6],[a7]
    move.w [Frame::COLOR,a6],-[a7]
    move.l #TargetForm,-[a7]
    move.l #SourceForm,-[a7]
    move.l a5,-[a7]
    move.w [Frame::RULE,a6],-[a7]
    CallGem VdiCopyTransparent
    adda.l #16,a7
    ShowTheMouse:
    CallGem ShowMouse
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Copies a part of the screen to another place on the screen.
;; In: a7 = the stack, with the return address; the way to combine the two, a word; and three pairs of words: the first
;;   column and line of the source, those of the target, and the width and the height
.proc CopyOnScreen
    .enum Frame
        RULE = 8
        SOURCE_X = $A
        SOURCE_Y = $C
        TARGET_X = $E
        TARGET_Y = $10
        WIDTH = $12
        HEIGHT = $14
    .endenum
    link a6,#-4
    move.w #-1,[a7]
    move.w #-1,-[a7]
    move.w [Frame::RULE,a6],-[a7]
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    clr.w -[a7]
    move.w [Frame::TARGET_Y,a6],-[a7]
    move.w [Frame::TARGET_X,a6],-[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.w [Frame::SOURCE_Y,a6],-[a7]
    move.w [Frame::SOURCE_X,a6],-[a7]
    clr.l -[a7]
    CallGem CopyPixels
    adda.l #28,a7
    ReturnGem 0
.endproc

;; Converts a picture of one plane from the VDI's standard form to that of the screen.
;; In: a7 = the stack, with the return address; the address of the picture and the bytes of its lines; the address for
;;   the converted one and the bytes of its lines, which can be the same; and the number of the lines
;; Uses: d0-d2, a0-a2
.proc ConvertPicture
    .enum Frame
        SOURCE = 8
        SOURCE_BYTES = $C
        TARGET = $E
        TARGET_BYTES = $12
        HEIGHT = $14
    .endenum
    ; D7: the height.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::HEIGHT,a6],d7
    move.w d7,[a7]
    move.w [Frame::SOURCE_BYTES,a6],-[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    move.l #SourceForm,-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.w #1,[SourceForm + MemoryForm::IS_STANDARD]
    move.w #1,[SourceForm + MemoryForm::PLANES]
    move.w d7,[a7]
    move.w [Frame::TARGET_BYTES,a6],-[a7]
    move.l [Frame::TARGET,a6],-[a7]
    move.l #TargetForm,-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.l #TargetForm,[a7]
    move.l #SourceForm,-[a7]
    CallGem VdiConvertForm
    addq.l #4,a7
    ReturnGem SAVED_D7
.endproc

;; Works out the AES's measures from what the VDI has told about the screen, and sets the drawing to known values.
;; Uses: d0-d2, a0-a2
.proc MeasureScreen
    .enum Frame
        LOCALS = -2
        UNUSED = -2
    .endenum
    ; D7: the colors.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    moveq #-1,d0
    move.w d0,[LineColorNow]
    move.w d0,[TextColorNow]
    move.w d0,[FillColorNow]
    move.w d0,[WriteModeNow]
    moveq #-1,d0
    move.w d0,[FontNow]
    move.w d0,[FillPatternNow]
    move.w d0,[FillKindNow]
    clr.w [ClipX]
    clr.w [ClipY]
    move.w [GemLastColumn],d0
    addq.w #1,d0
    move.w d0,[ClipWidth]
    move.w d0,[GemScreenWidth]
    move.w [GemLastLine],d0
    addq.w #1,d0
    move.w d0,[ClipHeight]
    move.w d0,[GemScreenHeight]
    move.w [ColorCount],d7
    clr.w [ScreenPlaneCount]
    bra CountPlane
    NextPlane:
    asr.w #1,d7
    addq.w #1,[ScreenPlaneCount]
    CountPlane:
    cmp.w #1,d7
    bne NextPlane

    ; The sizes of the two fonts.
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_TEXT_FACTS,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.w [VdiAnsweredPoints],[LetterInkWidth]
    move.w [VdiAnsweredPoints + 2],d0
    move.w d0,[LetterBaseline]
    move.w d0,[NormalFontHeight]
    move.w [VdiAnsweredPoints + 4],[LetterWidth]
    move.w [VdiAnsweredPoints + 6],[LetterHeight]
    move.l #SmallLetterHeight,[a7]
    move.l #SmallLetterWidth,-[a7]
    move.l #SmallBaseline,-[a7]
    move.l #SmallInkWidth,-[a7]
    move.w [SmallFontHeight],-[a7]
    CallGem VdiTextHeight
    adda.l #14,a7
    move.l a6,[a7]
    subq.l #-Frame::UNUSED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::UNUSED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::UNUSED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::UNUSED,[a7]
    move.w [NormalFontHeight],-[a7]
    CallGem VdiTextHeight
    adda.l #14,a7

    ; What fits onto the screen.
    move.w [GemScreenWidth],d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[TextColumns]
    move.w [GemScreenHeight],d0
    ext.l d0
    divs [LetterHeight],d0
    move.w d0,[TextRows]
    move.w [LetterHeight],d0
    addq.w #3,d0
    move.w d0,[BoxHeight]
    move.w [GemPixelHeight],d0
    muls [BoxHeight],d0
    ext.l d0
    divs [GemPixelWidth],d0
    move.w d0,[BoxWidth]
    move.w #7,[a7]
    move.w #VDI_LINE_STYLE,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w #1,[a7]
    CallGem VdiLineWidth
    move.w #-1,[a7]
    move.w #VDI_LINE_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w [GemScreenHeight],[a7]
    move.w [GemScreenWidth],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l #ScreenArea,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.w [GemScreenHeight],[a7]
    move.w [BoxHeight],d0
    sub.w d0,[a7]
    move.w [GemScreenWidth],-[a7]
    move.w [BoxHeight],-[a7]
    clr.w -[a7]
    move.l #DesktopArea,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l #NoArea,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w [GemScreenHeight],d0
    move.w [BoxHeight],d1
    asl.w #1,d1
    sub.w d1,d0
    ext.l d0
    divs #2,d0
    move.w d0,-[a7]
    move.w [GemScreenWidth],d0
    sub.w [BoxWidth],d0
    ext.l d0
    divs #2,d0
    move.w d0,-[a7]
    move.l #CenterArea,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.w [BoxHeight],[a7]
    move.w [GemScreenWidth],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l #MenuBarArea,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.l #VdiWords,[VdiWordsAddress]
    ReturnGem SAVED_D7
.endproc

;; Fills a rectangle with a pattern in the color that was set last.
;; In: a7 = the stack, with the return address; how to combine it with the screen; the kind of the fill, <FillKind>; the
;;   pattern's number; and the column, the line, the width and the height of the rectangle: words
.proc FillWithPattern
    .enum Frame
        MODE = 8
        KIND = $A
        PATTERN = $C
        X = $E
        Y = $10
        WIDTH = $12
        HEIGHT = $14
    .endenum
    ; A5: the corners. D3: the height. D4: the width. D7: the pattern.
    link a6,#0
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::PATTERN,a6],d7
    move.w [Frame::X,a6],d6
    move.w [Frame::Y,a6],d5
    move.w [Frame::WIDTH,a6],d4
    move.w [Frame::HEIGHT,a6],d3
    movea.l #VdiPoints,a5
    clr.w [a7]
    clr.w -[a7]
    clr.l -[a7]
    move.l #TargetForm,-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.w d6,[a5]
    move.w d5,[2,a5]
    move.w d6,d0
    add.w d4,d0
    subq.w #1,d0
    move.w d0,[4,a5]
    move.w d5,d0
    add.w d3,d0
    subq.w #1,d0
    move.w d0,[6,a5]
    move.w [TextColorNow],[a7]
    move.w [Frame::MODE,a6],-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.w [Frame::KIND,a6],d0
    cmp.w [FillKindNow],d0
    beq TestPattern
    move.w [Frame::KIND,a6],[a7]
    move.w #VDI_FILL_KIND,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w [Frame::KIND,a6],[FillKindNow]
    TestPattern:
    cmp.w [FillPatternNow],d7
    beq FillIt
    move.w d7,[a7]
    move.w #VDI_FILL_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.w d7,[FillPatternNow]
    FillIt:
    move.l #TargetForm,[a7]
    move.l a5,-[a7]
    CallGem VdiFill
    addq.l #4,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells how wide a letter's room is in one of the AES's fonts.
;; In: a7 = the stack, with the return address and the font, a word
;; Out: d0 = the width, or 0 when there is no such font, a word
;; Uses: d1-d2, a0-a2
.proc GetFontWidth
    .enum Frame
        FONT = 8
    .endenum
    ; D7: the font.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::FONT,a6],d7
    cmp.w #NORMAL_FONT,d7
    bne TestSmall
    move.w [LetterWidth],d0
    bra Return
    TestSmall:
    cmp.w #SMALL_FONT,d7
    bne NoFont
    move.w [SmallLetterWidth],d0
    bra Return
    NoFont:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Tells how high a letter's room is in one of the AES's fonts.
;; In: a7 = the stack, with the return address and the font, a word
;; Out: d0 = the height, or 0 when there is no such font, a word
;; Uses: d1-d2, a0-a2
.proc GetFontHeight
    .enum Frame
        FONT = 8
    .endenum
    ; D7: the font.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::FONT,a6],d7
    cmp.w #NORMAL_FONT,d7
    bne TestSmall
    move.w [LetterHeight],d0
    bra Return
    TestSmall:
    cmp.w #SMALL_FONT,d7
    bne NoFont
    move.w [SmallLetterHeight],d0
    bra Return
    NoFont:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Makes words of a text in <VdiWords>, and tells how many of its characters fit into a width.
;; In: a7 = the stack, with the return address; the font, a word; the address of the text; and three addresses of words:
;;   the room's width, the room's height, and one for the answer
;; Out: d0 = the characters that fit, 0 when the font is another or higher than the room; the width and the height are
;;   those of the text, but are left as they are when they are smaller, and 0 for another font
.proc FitText
    .enum Frame
        FONT = 8
        TEXT = $A
        WIDTH = $E
        HEIGHT = $12
        COUNT = $16
    .endenum
    ; A3: the count. A4: the height. A5: the width. D5: the letter height. D6: the letter width. D7: the font.
    link a6,#0
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::FONT,a6],d7
    movea.l [Frame::WIDTH,a6],a5
    movea.l [Frame::HEIGHT,a6],a4
    movea.l [Frame::COUNT,a6],a3
    move.w d7,[a7]
    CallGem GetFontWidth
    move.w d0,d6
    move.w d7,[a7]
    CallGem GetFontHeight
    move.w d0,d5
    move.l [Frame::TEXT,a6],[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #4,a7
    move.w d0,[a3]
    move.w d6,d0
    muls [a3],d0
    move.w d0,[a7]
    move.w [a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[a5]
    move.w d5,[a7]
    move.w [a4],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[a4]
    move.w [a4],d0
    ext.l d0
    divs d5,d0
    beq NoFont
    move.w [a5],d0
    ext.l d0
    divs d6,d0
    move.w d0,[a7]
    move.w [a3],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    KeepCount:
    move.w d0,[a3]
    bra Return
    NoFont:
    clr.w [a3]
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the characters in <VdiWords>.
;; In: a7 = the stack, with the return address; the font; the column and the line of the place; and the number of the
;;   characters: words. With another font than <NORMAL_FONT> or <SMALL_FONT>, the one from before is used, and the line
;;   is that of the characters' foot.
.proc DrawLettersAt
    .enum Frame
        LOCALS = -2
        UNUSED = -2
        FONT = 8
        X = $A
        Y = $C
        COUNT = $E
    .endenum
    ; D7: the font.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    move.w [Frame::FONT,a6],d7
    move.w [Frame::X,a6],d6
    move.w [Frame::Y,a6],d5
    cmp.w #3,d7
    bne TestSmall
    cmp.w [FontNow],d7
    beq ToBaseline
    move.l #LetterHeight,[a7]
    move.l #LetterWidth,-[a7]
    move.l #LetterBaseline,-[a7]
    move.l #LetterInkWidth,-[a7]
    move.w [NormalFontHeight],-[a7]
    CallGem VdiTextHeight
    adda.l #14,a7
    move.w d7,[FontNow]
    ToBaseline:
    add.w [LetterBaseline],d5
    TestSmall:
    cmp.w #SMALL_FONT,d7
    bne DrawIt
    cmp.w [FontNow],d7
    beq ToSmallBaseline
    move.l #SmallLetterHeight,[a7]
    move.l #SmallLetterWidth,-[a7]
    move.l #SmallBaseline,-[a7]
    move.l #SmallInkWidth,-[a7]
    move.w [SmallFontHeight],-[a7]
    CallGem VdiTextHeight
    adda.l #14,a7
    move.w d7,[FontNow]
    ToSmallBaseline:
    add.w [SmallBaseline],d5
    DrawIt:
    move.w #8,[VdiControl]
    move.w #1,[VdiControl + ControlArray::INPUT_POINTS]
    move.w [VdiHandle],[VdiControl + ControlArray::HANDLE]
    move.w d6,[VdiPoints]
    move.w d5,[VdiPoints + 2]
    move.w [Frame::COUNT,a6],[VdiControl + ControlArray::INPUT_WORDS]
    jsr [RunVdiCall]
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Draws dotted lines from point to point. The pattern's start depends on the line's place, so that two lines at the
;; same place cancel each other when they are drawn by inverting.
;; In: a7 = the stack, with the return address, the number of the points, a word, and their address
.proc DrawDottedLines
    .enum Frame
        COUNT = 8
        POINTS = $A
    .endenum
    ; A4: the start. A5: the points. D6: the index. D7: the pattern.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::POINTS,a6],a5
    moveq #1,d6
    bra TestIndex
    NextLine:
    move.w [a5],d0
    cmp.w [4,a5],d0
    bne ChooseStart
    move.w [a5],d0
    and.w #1,d0
    move.w [2,a5],d1
    and.w #1,d1
    asl.w #1,d1
    or.w d1,d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l #UprightDots,a0
    move.w [a0],d7
    bra DrawIt
    ChooseStart:
    move.w [a5],d0
    cmp.w [4,a5],d0
    bge FromSecond
    move.l a5,d0
    bra TakePattern
    FromSecond:
    move.l a5,d0
    addq.l #4,d0
    TakePattern:
    movea.l d0,a4
    move.w [2,a4],d0
    and.w #1,d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l #LevelDots,a0
    move.w [a0],d7
    DrawIt:
    move.w d7,[a7]
    move.w #VDI_LINE_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    move.l a5,[a7]
    move.w #2,-[a7]
    CallGem VdiPolyline
    addq.l #2,a7
    addq.l #4,a5
    addq.w #1,d6
    TestIndex:
    cmp.w [Frame::COUNT,a6],d6
    blt NextLine
    move.w #-1,[a7]
    move.w #VDI_LINE_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
