; retrocore: style=strict
;; TOS: THE AES'S DRAWING
;;
;; What the AES draws objects, windows and icons with, by calls of the VDI. The routines remember what was set last, in
;; <LineColorNow> and the variables like it, and leave out the calls that would change nothing. All of them draw within
;; the rectangle of <SetDrawingArea>. Tos.asm describes the system as a whole.

;; Takes the memory for what is under a menu or an alert, and describes it in <MenuSave>. Up to TOS 1.04 it is a quarter
;; of the screen's bytes, but at least <SMALLEST_SAVE>. From TOS 1.06 on it is always <SMALLEST_SAVE>, though the
;; quarter is still worked out.
.proc MakeMenuSave
    link a6,#-4
    clr.l [a7]
    clr.l -[a7]
    move.l #MenuSave,-[a7]
    CallGem SetForm
    addq.l #8,a7

    ; The pixels, times the planes, by 32: the bytes of a quarter of the screen.
    move.w [GemLastLine],d0
    addq.w #1,d0
    move.w [GemLastColumn],d1
    addq.w #1,d1
    muls d1,d0
    move.l d0,[MenuSaveBytes]
    move.l #32,-[a7]
    move.l [MenuSaveBytes],-[a7]
    movea.w [ScreenPlaneCount],a0
    move.l a0,-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[MenuSaveBytes]
    .if TOS_VERSION < $106
    cmpi.l #SMALLEST_SAVE,[MenuSaveBytes]
    bge TakeIt
    .endif
    move.l #SMALLEST_SAVE,[MenuSaveBytes]
    TakeIt:
    move.l [MenuSaveBytes],[a7]
    CallGem CallMalloc
    move.l d0,[MenuSave]
    ReturnGem 0
.endproc

;; Moves the four sides of a rectangle inwards, or with a number below 0 outwards.
.proc ShrinkRectangle
    .enum Frame
        RECTANGLE = 4
        DISTANCE = 8
    .endenum
    movea.l [Frame::RECTANGLE,a7],a0
    move.w [Frame::DISTANCE,a7],d1
    add.w d1,[a0]+
    add.w d1,[a0]+
    asl.w #1,d1
    sub.w d1,[a0]+
    sub.w d1,[a0]+
    rts
.endproc

;; Fills a rectangle with a color and a pattern, which replace what was there.
;; In: a7 = the stack, with the return address, the color and the pattern, 0 to 7, which are words, and the address of a
;;   <Rectangle>
.proc FillArea
    ; D3: the color. D4: the pattern. D5: the fill kind.
    movem.l d3-d5/a3,-[a7]
    movem.w [$14,a7],d3-d4
    movea.l [$18,a7],a3

    ; The pattern 0 is none, and 7 the full color.
    moveq #FillKind::PATTERN,d5
    tst.w d4
    bne TestFull
    clr.w d5
    TestFull:
    cmp.w #7,d4
    bne SetColor
    moveq #FillKind::SOLID,d5
    SetColor:
    move.w d3,-[a7]
    move.w #VDI_FILL_COLOR,-[a7]
    CallGem CallVdiWithWord
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.w #REPLACE_MODE,-[a7]
    CallGem FillWithPattern
    lea [$12,a7],a7
    movem.l [a7]+,d3-d5/a3
    rts
.endproc

;; Finds where a text goes in a rectangle, and cuts it to the rectangle's width. It leaves the text's words in
;; <VdiWords> for <DrawLettersAt>.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; the width and the height of the room; and the address of a <Rectangle>, whose place
;;   is that of the room
;; Out: d0 = the characters that fit, 0 for none or another font; the <Rectangle> has the text's place and size
.proc PlaceText
    ; D3: whether to align. D5: the half. D6: the width. D7: the height.
    movem.l d0-d7/a3,-[a7]
    move.w [$28,a7],d3
    movem.w [$30,a7],d6-d7
    movea.l [$34,a7],a3

    ; The answer goes into the room where D0 was kept.
    lea [2,a7],a1
    move.l a1,-[a7]
    lea [Rectangle::HEIGHT,a3],a1
    move.l a1,-[a7]
    lea [Rectangle::WIDTH,a3],a1
    move.l a1,-[a7]
    move.l [$38,a7],-[a7]
    move.w [$3A,a7],-[a7]
    CallGem FitText
    lea [$12,a7],a7

    ; A text that is lower than the room goes into its middle.
    sub.w [Rectangle::HEIGHT,a3],d7
    ble TestWidth
    move.w d7,d5
    addq.w #1,d5
    ext.l d5
    asr.w #1,d5
    add.w d5,[Rectangle::Y,a3]
    TestWidth:
    sub.w [Rectangle::WIDTH,a3],d6
    ble Return
    cmp.w #2,d3
    bne TestRight
    move.w d6,d5
    addq.w #1,d5
    ext.l d5
    asr.w #1,d5
    add.w d5,[a3]
    bra Return
    TestRight:
    cmp.w #1,d3
    bne Return
    add.w d6,[a3]
    Return:
    movem.l [a7]+,d0-d7/a3
    rts
.endproc

;; Draws a text in a rectangle.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; and that of a <Rectangle>
.proc DrawTextIn
    movem.l d0-d1/a3,-[a7]
    movea.l a7,a3
    movea.l [$18,a7],a0
    move.l [a0]+,[a3]
    move.l [a0]+,[Rectangle::WIDTH,a3]
    move.l a3,-[a7]
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [$1C,a7],-[a7]
    move.w [$1E,a7],-[a7]
    move.w [$1E,a7],-[a7]
    CallNear PlaceText
    lea [$10,a7],a7
    tst.w d0
    ble Return
    move.w d0,-[a7]
    move.l [a3],-[a7]
    move.w [$18,a7],-[a7]
    CallGem DrawLettersAt
    addq.l #8,a7
    Return:
    movem.l [a7]+,d0-d1/a3
    rts
.endproc

;; Takes the word with the colors of an object apart. From the highest bits down it has the border's color, 4 bits, the
;; text's, 4 bits, a bit for text that replaces its background, the pattern, 3 bits, and the color inside, 4 bits.
.proc SplitColors
    .enum Frame
        COLORS = 4
        BORDER_COLOR = 6
        TEXT_COLOR = $A
        PATTERN = $E
        FILL_COLOR = $12
        MODE = $16
    .endenum
    move.w [Frame::COLORS,a7],d0
    movea.l [Frame::BORDER_COLOR,a7],a0
    move.w d0,d1
    lsr.w #8,d1
    move.w d1,d2
    asr.w #4,d1
    and.w #$F,d1
    move.w d1,[a0]
    and.w #$F,d2
    movea.l [Frame::TEXT_COLOR,a7],a0
    move.w d2,[a0]
    move.w d0,d1
    and.w #$FF,d1
    move.w d1,d2
    asr.w #4,d1
    and.w #$F,d1
    movea.l [Frame::PATTERN,a7],a0
    move.w d1,[a0]
    movea.l [Frame::MODE,a7],a1
    btst #3,[1,a0]
    beq LeaveBackground
    andi.w #7,[a0]
    move.w #REPLACE_MODE,[a1]
    bra SetFillColor
    LeaveBackground:
    move.w #TRANSPARENT_MODE,[a1]
    SetFillColor:
    and.w #$F,d2
    movea.l [Frame::FILL_COLOR,a7],a1
    move.w d2,[a1]
    rts
.endproc

;; Draws an icon: its mask in the color of the background, its picture in the other color, its letter, and its name in a
;; box of the background's color. For a selected icon the two colors are exchanged.
;;
;; With <ObjectState::WITHOUT_MASK> in the state, when the background's color is 0, the mask and the box are left out.
;; In: a7 = the stack, with the return address; the state, <ObjectState>, a word; the addresses of the mask, the picture
;;   and the name; <IconDetails::LETTER>, <IconDetails::LETTER_X> and <IconDetails::LETTER_Y>; and the addresses of two
;;   rectangles, those of the picture and of the name
.proc DrawIcon
    ; D3: the background. D4: the color. D5: the letter. D6: the letter's column. D7: the letter's line.
    movem.l d3-d7/a3-a4,-[a7]
    movem.w [$2E,a7],d5-d7
    move.w d5,d4
    move.w #12,d0
    asr.w d0,d4
    and.w #$F,d4
    move.w d5,d3
    asr.w #8,d3
    and.w #$F,d3
    and.w #$FF,d5
    btst #0,[$21,a7]
    beq TestBackground
    exg d3,d4
    TestBackground:
    movem.l [$34,a7],a3-a4
    btst #6,[$21,a7]
    beq DrawMask
    tst.w d3
    beq DrawPicture
    DrawMask:
    move.l [$22,a7],d0
    move.w d4,d1
    move.w d3,d2
    bsr DrawIconPart
    move.l a4,-[a7]
    move.w #7,-[a7]
    move.w d3,-[a7]
    bsr.w FillArea
    addq.l #8,a7
    DrawPicture:
    move.l [$26,a7],d0
    move.w d3,d1
    move.w d4,d2
    bsr DrawIconPart
    move.w d4,-[a7]
    move.l #1 << 16 | TRANSPARENT_MODE,-[a7]
    CallGem SetColors
    addq.l #6,a7
    tst.w d5
    beq DrawName
    move.w d5,[VdiWords]
    move.w #1,-[a7]
    move.w [Rectangle::Y,a3],-[a7]
    add.w d7,[a7]
    move.w [a3],-[a7]
    add.w d6,[a7]
    move.w #SMALL_FONT,-[a7]
    CallGem DrawLettersAt
    addq.l #8,a7
    DrawName:
    move.w #2,-[a7]
    move.l a4,-[a7]
    move.l [$30,a7],-[a7]
    move.l #2 << 16 | SMALL_FONT,-[a7]
    bsr.w DrawTextIn
    lea [$E,a7],a7
    movem.l [a7]+,d3-d7/a3-a4
    rts
.endproc

;; Draws the mask or the picture of an icon: the pixels of its set bits.
;; In: a3 = the <Rectangle> of the place; d0 = the picture's address; d1 = the color of the bits that are 0, which isn't
;;   drawn; d2 = that of the set bits
;; Uses: d0-d2, a0-a2
.proc DrawIconPart
    move.w d1,-[a7]
    move.w d2,-[a7]
    move.w #TRANSPARENT_MODE,-[a7]
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.w [GemScreenWidth],d1
    ext.l d1
    divs #8,d1
    move.w d1,-[a7]
    move.l [a3],-[a7]
    clr.l -[a7]
    move.w [Rectangle::WIDTH,a3],d1
    ext.l d1
    divs #8,d1
    move.w d1,-[a7]
    clr.l -[a7]
    move.l d0,-[a7]
    CallGem CopyPixels
    lea [$1E,a7],a7
    rts
.endproc

;; Draws the frame of a rectangle, as many pixels thick as it is told: to the inside, or for a number below 0 to the
;; outside, and then with one more on the rectangle's edge. 0 draws nothing.
;; In: a7 = the stack, with the return address, a <Rectangle>, and the thickness, a word
.proc DrawFrame
    ; D3: the distance.
    movem.l d3/a3-a4,-[a7]
    suba.l #$10,a7
    movea.l a7,a3
    lea [8,a7],a4

    ; The rectangle is copied, and each frame is another copy that is made smaller.
    move.w [$28,a7],d3
    move.l [$20,a7],[a3]
    move.l [$24,a7],[Rectangle::WIDTH,a3]
    tst.w d3
    beq Return
    bge HideTheMouse
    subq.w #1,d3
    HideTheMouse:
    CallGem HideMouse
    NextFrame:
    tst.w d3
    ble StepInwards
    subq.w #1,d3
    bra DrawIt
    StepInwards:
    addq.w #1,d3
    DrawIt:
    move.l [a3],[a4]
    move.l [Rectangle::WIDTH,a3],[Rectangle::WIDTH,a4]
    move.w d3,-[a7]
    move.l a4,-[a7]
    CallNear ShrinkRectangle
    CallGem DrawEdge
    addq.l #6,a7
    tst.w d3
    bne NextFrame
    CallGem ShowMouse
    Return:
    lea [$10,a7],a7
    movem.l [a7]+,d3/a3-a4
    rts
.endproc

;; Has drawing keep to a rectangle, or with a width or a height of 0 draw everywhere.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Out: d0 = 1
.proc SetDrawingArea
    .enum Frame
        RECTANGLE = 4
    .endenum
    movea.l [Frame::RECTANGLE,a7],a0
    movea.l a0,a1
    lea [VdiPoints],a2
    pea [a2]
    clr.w d0
    move.w [a0]+,[ClipX]
    move.w [a0]+,[ClipY]
    move.w [a0]+,[ClipWidth]
    move.w [a0]+,[ClipHeight]
    beq SetIt
    tst.w [ClipWidth]
    beq SetIt

    ; The VDI takes the corners, and a word that is 1 to use them.
    move.l [a1],[a2]+
    move.l [a1]+,[a2]
    move.w [a1]+,d0
    subq.w #1,d0
    add.w d0,[a2]+
    move.w [a1]+,d0
    subq.w #1,d0
    add.w d0,[a2]+
    moveq #1,d0
    SetIt:
    move.w d0,-[a7]
    CallGem VdiClip
    addq.l #6,a7
    moveq #1,d0
    rts
.endproc

;; Tells the rectangle that drawing keeps to.
;; In: a7 = the stack, with the return address and the address for a <Rectangle>
.proc GetDrawingArea
    .enum Frame
        RECTANGLE = 4
    .endenum
    movea.l [Frame::RECTANGLE,a7],a0
    move.w [ClipX],[a0]+
    move.w [ClipY],[a0]+
    move.w [ClipWidth],[a0]+
    move.w [ClipHeight],[a0]+
    rts
.endproc

;; Whether some of a rectangle can be seen in the one of <SetDrawingArea>. One that ends just before its left or its top
;; edge counts as well.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Out: d0 = 1 when some of it can be seen or drawing goes everywhere, and otherwise 0
.proc IsInClip
    .enum Frame
        RECTANGLE = 4
    .endenum
    move.w [ClipWidth],d1
    beq IsVisible
    move.w [ClipHeight],d2
    beq IsVisible
    movea.l [Frame::RECTANGLE,a7],a0
    lea [ClipX],a1
    lea [ClipY],a2
    move.w [a0]+,d0
    add.w [a1],d1
    cmp.w d1,d0
    bge IsOutside
    move.w [a0]+,d1
    add.w [a2],d2
    cmp.w d2,d1
    bge IsOutside
    add.w [a0]+,d0
    cmp.w [a1],d0
    blt IsOutside
    add.w [a0]+,d1
    cmp.w [a2],d1
    blt IsOutside
    IsVisible:
    moveq #1,d0
    rts
    IsOutside:
    moveq #0,d0
    rts
.endproc

;; Draws dotted lines from point to point, as the outline of an icon that is dragged.
;; In: a7 = the stack, with the return address; the column and the line that are added to each point, and the number of
;;   the points, which are words; and the address of the points
.proc DrawOutline
    lea [4,a7],a0
    move.w [a0]+,d0
    move.w [a0]+,d1
    move.w [a0]+,d2
    movea.l [a0]+,a1
    lea [VdiPoints],a0
    move.l a0,-[a7]
    move.w d2,-[a7]
    bra CountPoint
    NextPoint:
    move.l [a1]+,[a0]
    add.w d0,[a0]+
    add.w d1,[a0]+
    CountPoint:
    subq.w #1,d2
    bge NextPoint
    bsr.w DrawDottedLines
    addq.l #6,a7
    rts
.endproc

;; Draws a line.
;; In: a7 = the stack, with the return address and the line's two ends, four words
.proc DrawStraightLine
    .enum Frame
        ENDS = 4
    .endenum
    CallGem HideMouse
    lea [Frame::ENDS,a7],a0
    move.l a0,-[a7]
    move.w #2,-[a7]
    CallGem VdiPolyline
    addq.l #6,a7
    CallGem ShowMouse
    rts
.endproc

;; Sets how the VDI combines what it draws with the screen, and the color of text or lines. It keeps the first of
;; <VdiWords>.
;; In: a7 = the stack, with the return address; 1 for text and 0 for lines; how to combine, from <REPLACE_MODE> to
;;   <INVERT_MODE>; and the color: words
.proc SetColors
    ; D3: whether it is text. D4: the color.
    lea [4,a7],a0
    movem.l d3-d4/a3-a4,-[a7]
    lea [VdiWords],a3
    lea [VdiControl],a4
    move.w [a3],-[a7]
    move.w [a0]+,d3
    move.w [a0]+,d0
    move.w [a0]+,d4
    clr.w [ControlArray::INPUT_POINTS,a4]
    move.w #1,[ControlArray::INPUT_WORDS,a4]
    move.w [VdiHandle],[ControlArray::HANDLE,a4]
    lea [WriteModeNow],a0
    cmp.w [a0],d0
    beq TestText
    move.w #VDI_WRITE_MODE,[a4]
    move.w d0,[a3]
    move.w d0,[a0]
    CallGem RunVdiCall
    TestText:
    tst.w d3
    beq TestLine
    lea [TextColorNow],a0
    cmp.w [a0],d4
    beq Return
    moveq #VDI_TEXT_COLOR,d0
    bra SetIt
    TestLine:
    lea [LineColorNow],a0
    cmp.w [a0],d4
    beq Return
    moveq #VDI_LINE_COLOR,d0
    SetIt:
    move.w d0,[a4]
    move.w d4,[a3]
    move.w d4,[a0]
    CallGem RunVdiCall
    Return:
    move.w [a7]+,[a3]
    movem.l [a7]+,d3-d4/a3-a4
    rts
.endproc

;; Puts the corners of a rectangle into <VdiPoints>, the first one again at the end, so that they are five points.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc SetCorners
    .enum Frame
        RECTANGLE = 4
    .endenum
    movea.l [Frame::RECTANGLE,a7],a0
    move.l [a0]+,d0
    move.w [a0]+,d1
    subq.w #1,d1
    move.w [a0]+,d2
    subq.w #1,d2
    lea [VdiPoints],a1
    move.l d0,[a1]+
    move.l d0,[a1]
    add.w d1,[a1]
    move.l [a1]+,[a1]+
    move.l d0,[a1]
    add.w d2,-[a1]
    move.l [a1]+,[a1]+
    move.w d0,[a1]
    rts
.endproc

;; Draws the outline of a rectangle, one pixel thick.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc DrawEdge
    .enum Frame
        RECTANGLE = 4
    .endenum
    move.l [Frame::RECTANGLE,a7],-[a7]
    bsr SetCorners
    move.l #VdiPoints,[a7]
    move.w #5,-[a7]
    CallGem VdiPolyline
    addq.l #6,a7
    rts
.endproc

;; Describes a picture in memory of one plane, or the screen.
;; In: a7 = the stack, with the return address; the address of a <MemoryForm>; the picture's address, or 0 for the
;;   screen; the bytes of its lines, and the number of the lines, which are words
.proc SetForm
    lea [4,a7],a0
    lea [GemLastColumn],a1
    movea.l [a0]+,a2
    move.l [a0]+,[a2]+
    bne DescribePicture
    move.w [a1]+,d0
    addq.w #1,d0
    move.w d0,[a2]+
    move.w [a1]+,[a2]
    addq.w #1,[a2]+
    lsr.w #4,d0
    move.w d0,[a2]+
    clr.w [a2]+
    move.w [ScreenPlaneCount],[a2]
    rts
    DescribePicture:
    move.w [a0]+,d0
    lsl.w #3,d0
    move.w d0,[a2]+
    move.w [a0]+,[a2]+
    lsr.w #4,d0
    move.w d0,[a2]+
    clr.w [a2]+
    move.w #1,[a2]
    rts
.endproc

;; Copies pixels between a picture and the screen, or on the screen.
;; In: a7 = the stack, with the return address; the source: its address, or 0 for the screen, the first column and line,
;;   and the bytes of its lines; the target in the same way; the width and the height; the way to combine them; and two
;;   words of colors, for the bits that are set and those that are 0. When the first color is -1, all planes are copied,
;;   and otherwise one plane is drawn in these colors.
.proc CopyPixels
    movem.l d3-d4/a3-a5,-[a7]
    lea [$18,a7],a3
    lea [SourceForm],a4
    lea [TargetForm],a5
    move.w [$16,a3],d3
    move.w d3,-[a7]
    movea.l [a3]+,a0
    move.l [a3]+,d4
    move.w [a3]+,-[a7]
    pea [a0]
    pea [a4]
    bsr SetForm
    CallGem HideMouse
    move.w d3,[a7]
    movea.l [a3]+,a0
    move.l [a3]+,d3
    move.w [a3]+,-[a7]
    pea [a0]
    pea [a5]
    bsr SetForm

    ; The corners of the two rectangles.
    lea [VdiPoints],a0
    movea.l a0,a1
    move.w [a3]+,d0
    subq.w #1,d0
    move.w [a3]+,d1
    subq.w #1,d1
    move.l d4,[a0]+
    move.l d4,[a0]
    add.w d0,[a0]+
    add.w d1,[a0]+
    move.l d3,[a0]+
    move.l d3,[a0]
    add.w d0,[a0]+
    add.w d1,[a0]+
    move.w [a3]+,d0
    move.l [a3],[a7]
    pea [a5]
    pea [a4]
    pea [a1]
    move.w d0,-[a7]
    cmpi.w #-1,[a3]
    beq CopyPlanes
    CallGem VdiCopyTransparent
    bra ShowTheMouse
    CopyPlanes:
    CallGem VdiCopyOpaque
    ShowTheMouse:
    CallGem ShowMouse
    lea [$24,a7],a7
    movem.l [a7]+,d3-d4/a3-a5
    rts
.endproc

;; Copies a part of the screen to another place on the screen.
;; In: a7 = the stack, with the return address; the way to combine the two, a word; and three pairs of words: the first
;;   column and line of the source, those of the target, and the width and the height
.proc CopyOnScreen
    lea [$E,a7],a0
    moveq #-1,d0
    move.l d0,-[a7]
    move.w [-$A,a0],-[a7]
    move.l [a0],-[a7]
    clr.w -[a7]
    move.l -[a0],-[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.l -[a0],-[a7]
    clr.l -[a7]
    CallNear CopyPixels
    lea [$1E,a7],a7
    rts
.endproc

;; Converts a picture of one plane from the VDI's standard form to that of the screen.
;; In: a7 = the stack, with the return address; the address of the picture and the bytes of its lines; the address for
;;   the converted one and the bytes of its lines, which can be the same; and the number of the lines
;; Uses: d0-d3, a0-a2
.proc ConvertPicture
    movem.l a3-a5,-[a7]
    lea [$1C,a7],a3
    move.w [a3],d3
    lea [SourceForm],a4
    lea [TargetForm],a5
    move.w d3,-[a7]
    move.w -[a3],-[a7]
    move.l -[a3],-[a7]
    pea [a5]
    bsr.w SetForm
    move.w d3,-[a7]
    move.w -[a3],-[a7]
    move.l -[a3],-[a7]
    pea [a4]
    bsr.w SetForm

    ; <MemoryForm::IS_STANDARD> and <MemoryForm::PLANES>.
    move.l #1 << 16 | 1,[MemoryForm::IS_STANDARD,a4]
    pea [a5]
    pea [a4]
    CallGem VdiConvertForm
    lea [$20,a7],a7
    movem.l [a7]+,a3-a5
    rts
.endproc

;; Works out the AES's measures from what the VDI has told about the screen, and sets the drawing to known values.
;; Uses: d0-d2, a0-a3
.proc MeasureScreen
    ; D3: the width. D4: the height.
    movem.l d3-d6,-[a7]

    ; No color, font or pattern is known, so that the first use of each sets it.
    moveq #-1,d0
    move.w d0,[LineColorNow]
    move.w d0,[TextColorNow]
    move.w d0,[FillColorNow]
    move.w d0,[WriteModeNow]
    move.w d0,[FontNow]
    move.w d0,[FillPatternNow]
    move.w d0,[FillKindNow]

    ; The screen's size, and its planes: how often the number of the colors can be halved.
    clr.w [ClipX]
    clr.w [ClipY]
    lea [GemLastColumn],a3
    move.w [a3]+,d3
    addq.w #1,d3
    move.w d3,[ClipWidth]
    move.w d3,[GemScreenWidth]
    move.w [a3]+,d4
    addq.w #1,d4
    move.w d4,[ClipHeight]
    move.w d4,[GemScreenHeight]
    move.w [ColorCount - GemScaling,a3],d0
    clr.w d1
    CountPlane:
    lsr.w #1,d0
    beq KeepPlanes
    addq.w #1,d1
    bra CountPlane
    KeepPlanes:
    move.w d1,[ScreenPlaneCount]

    ; The two fonts' characters.
    clr.l -[a7]
    move.w #VDI_TEXT_FACTS,-[a7]
    CallGem CallVdi
    lea [VdiAnsweredPoints],a1
    move.w [a1]+,[LetterInkWidth]
    move.w [a1],[NormalFontHeight - GemScaling,a3]
    move.w [a1]+,[LetterBaseline]
    move.w [a1]+,d5
    move.w d5,[LetterWidth]
    move.w [a1]+,d6
    move.w d6,[LetterHeight]
    pea [SmallLetterHeight]
    pea [SmallLetterWidth]
    pea [SmallBaseline]
    pea [SmallInkWidth]
    move.w [SmallFontHeight - GemScaling,a3],-[a7]
    CallGem VdiTextHeight
    lea [a7],a0
    pea [a0]
    pea [a0]
    pea [a0]
    pea [a0]
    move.w [NormalFontHeight - GemScaling,a3],-[a7]
    CallGem VdiTextHeight

    ; How much text fits on the screen.
    move.w d3,d0
    ext.l d0
    divs d5,d0
    move.w d0,[TextColumns]
    move.w d4,d0
    ext.l d0
    divs d6,d0
    move.w d0,[TextRows]

    ; The boxes of the windows are as high as the text and 3 lines, and as wide as that is on the monitor.
    addq.w #3,d6
    move.w d6,[BoxHeight]
    addq.w #2,a3
    move.w [a3]+,d0
    move.w [a3]+,d5
    muls d6,d5
    divs d0,d5
    move.w d5,[BoxWidth]
    .if TOS_VERSION >= $162

    ; But they are at least as wide as a character and 2 pixels.
    move.w d5,d0
    subq.w #2,d0
    cmp.w [LetterWidth],d0
    bge HasBoxWidth
    move.w [LetterWidth],d5
    addq.w #2,d5
    move.w d5,[BoxWidth]
    HasBoxWidth:
    .endif

    ; Lines have the program's own pattern, and the width 1.
    pea [VDI_LINE_STYLE << 16 | 7]
    CallGem CallVdiWithWord
    move.w #1,[a7]
    CallGem VdiLineWidth
    pea [VDI_LINE_PATTERN << 16 | $FFFF]
    CallGem CallVdiWithWord

    ; The rectangles that are often used.
    lea [ScreenArea],a0
    clr.l [a0]+
    move.w d3,[a0]+
    move.w d4,[a0]+
    lea [DesktopArea],a0
    clr.w [a0]+
    move.w d6,[a0]+
    move.w d3,[a0]+
    move.w d4,[a0]
    sub.w d6,[a0]
    lea [NoArea],a0
    clr.l [a0]+
    clr.l [a0]+
    lea [MenuBarArea],a0
    clr.l [a0]+
    move.w d3,[a0]+
    move.w d6,[a0]
    lea [CenterArea],a0
    sub.w d5,d3
    lsr.w #1,d3
    move.w d3,[a0]+
    move.w d4,[a0]
    move.w d6,d0
    add.w d0,d0
    sub.w d0,[a0]
    lsr [a0]+
    move.w d5,[a0]+
    move.w d6,[a0]

    ; The routine gives its stack back in one step at the end.
    move.l #VdiWords,[VdiWordsAddress]
    lea [$32,a7],a7
    movem.l [a7]+,d3-d6
    rts
.endproc

;; Fills a rectangle with a pattern in the color that was set last.
;; In: a7 = the stack, with the return address; how to combine it with the screen; the kind of the fill, <FillKind>; the
;;   pattern's number; and the column, the line, the width and the height of the rectangle: words
.proc FillWithPattern
    move.l a3,-[a7]
    lea [8,a7],a3
    move.w [TextColorNow],-[a7]
    move.w [a3]+,-[a7]
    move.w #1,-[a7]
    CallNear SetColors
    lea [FillKindNow],a0
    move.w [a3]+,d0
    cmp.w [a0],d0
    beq TestPattern
    move.w d0,[a0]
    move.w d0,-[a7]
    move.w #VDI_FILL_KIND,-[a7]
    CallGem CallVdiWithWord
    addq.l #4,a7
    TestPattern:
    lea [FillPatternNow],a0
    move.w [a3]+,d0
    cmp.w [a0],d0
    beq SetPlace
    move.w d0,[a0]
    move.w d0,-[a7]
    move.w #VDI_FILL_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #4,a7
    SetPlace:
    lea [VdiPoints],a0
    move.l [a3],[a0]+
    move.l [a3]+,[a0]
    move.w [a3]+,d0
    subq.w #1,d0
    add.w d0,[a0]+
    move.w [a3],d0
    subq.w #1,d0
    add.w d0,[a0]

    ; The VDI needs a target, which is the screen.
    lea [TargetForm],a3
    clr.l -[a7]
    clr.l -[a7]
    pea [a3]
    bsr.w SetForm
    pea [a3]
    pea [VdiPoints]
    CallGem VdiFill
    lea [$1A,a7],a7
    movea.l [a7]+,a3
    rts
.endproc

;; Makes words of a text in <VdiWords>, and tells how many of its characters fit into a width.
;; In: a7 = the stack, with the return address; the font, a word; the address of the text; and three addresses of words:
;;   the room's width, the room's height, and one for the answer
;; Out: d0 = the characters that fit, 0 when the font is another or higher than the room; the width and the height are
;;   those of the text, but are left as they are when they are smaller, and 0 for another font
.proc FitText
    ; D3: the font.
    lea [4,a7],a0
    movem.l d3/a3-a5,-[a7]
    move.w [a0]+,d3
    move.l [a0]+,-[a7]
    movea.l [a0]+,a3
    movea.l [a0]+,a4
    movea.l [a0]+,a5
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #8,a7
    cmp.w #NORMAL_FONT,d3
    bne TestSmall
    move.w [LetterWidth],d1
    move.w [LetterHeight],d2
    bra TestWidth
    TestSmall:
    cmp.w #SMALL_FONT,d3
    bne NoFont
    move.w [SmallLetterWidth],d1
    move.w [SmallLetterHeight],d2
    TestWidth:
    muls d1,d0
    cmp.w [a3],d0
    ble KeepWidth
    move.w [a3],d0
    KeepWidth:
    move.w d0,[a3]
    cmp.w [a4],d2
    bgt NoRoom
    move.w d2,[a4]
    ext.l d0
    divs d1,d0
    bra Return
    NoFont:
    clr.w [a3]
    clr.w [a4]
    NoRoom:
    clr.w d0
    Return:
    move.w d0,[a5]
    movem.l [a7]+,d3/a3-a5
    rts
.endproc

;; Draws the characters in <VdiWords>.
;; In: a7 = the stack, with the return address; the font; the column and the line of the place; and the number of the
;;   characters: words. With another font than <NORMAL_FONT> or <SMALL_FONT>, the one from before is used, and the line
;;   is that of the characters' foot.
.proc DrawLettersAt
    ; D3: the font. D4: the place. D5: the count.
    lea [4,a7],a0
    movem.l d3-d5/a3-a4,-[a7]
    lea [FontNow],a3
    move.w [a0]+,d3
    move.l [a0]+,d4
    move.w [a0]+,d5
    lea [NormalFont,pc],a1
    cmp.w #NORMAL_FONT,d3
    beq TestFont
    lea [SmallFont,pc],a1
    cmp.w #SMALL_FONT,d3
    bne DrawIt
    TestFont:
    movea.l [a1]+,a4
    cmp.w [a3],d3
    beq GoToBaseline
    move.l [a1]+,-[a7]

    ; The address of the font's height, below the addresses that <VdiTextHeight> puts its answers to.
    move.l [a1]+,-[a7]
    move.l [a1]+,-[a7]
    move.l [a1]+,-[a7]
    movea.l [a1]+,a1
    move.w [a1],-[a7]
    CallGem VdiTextHeight
    lea [$12,a7],a7
    move.w d3,[a3]
    GoToBaseline:
    add.w [a4],d4
    DrawIt:
    lea [VdiControl],a1
    move.l #VDI_TEXT << 16 | 1,[a1]+
    addq.l #ControlArray::INPUT_POINTS,a1
    move.w d5,[a1]+
    addq.l #4,a1
    move.w [VdiHandle],[a1]+
    move.l d4,[VdiPoints]
    CallGem RunVdiCall
    movem.l [a7]+,d3-d5/a3-a4
    rts
.endproc

;; The normal font for <DrawLettersAt>: where its baseline and then its measures are, and the height to set.
NormalFont:
    Long LetterBaseline
    Long LetterHeight
    Long LetterWidth
    Long LetterBaseline
    Long LetterInkWidth
    Long NormalFontHeight

;; The same for the small font.
SmallFont:
    Long SmallBaseline
    Long SmallLetterHeight
    Long SmallLetterWidth
    Long SmallBaseline
    Long SmallInkWidth
    Long SmallFontHeight

;; Draws the dotted outline of a rectangle, as while a window or a box is moved.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc DrawDottedBox
    move.l [4,a7],-[a7]
    bsr.w SetCorners
    move.l #VdiPoints,[a7]
    move.w #4,-[a7]
    bsr.w DrawDottedLines

    ; The fourth side goes from the first point to the last one, so that it is drawn in the same direction as the
    ; second.
    movea.l [2,a7],a0
    addq.l #4,a0
    move.l [8,a0],[a0]+
    subq.w #1,-[a0]
    subq.w #2,[a7]
    bsr DrawDottedLines
    addq.l #6,a7
    rts
.endproc

;; Draws the four corners of a rectangle with dotted lines, each two boxes wide and high.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
.proc DrawDottedCorners
    ; D3: the width less 1. D4: the height less 1. D5: the width of a corner. D6: its height.
    movea.l [4,a7],a0
    movem.l d3-d6/a3,-[a7]
    move.w [BoxWidth],d5
    add.w d5,d5
    move.w [BoxHeight],d6
    add.w d6,d6
    lea [VdiPoints],a3
    move.l a3,-[a7]
    move.w #3,-[a7]
    move.l [a0],[a3]+
    add.w d6,[-2,a3]
    move.l [a0],[a3]+
    move.l [a0]+,[a3]
    add.w d5,[a3]
    move.w [a0]+,d3
    subq.w #1,d3
    move.w [a0]+,d4
    subq.w #1,d4
    bsr DrawDottedLines
    sub.w d5,[a3]
    add.w d3,[a3]
    move.l [a3],-[a3]
    move.l [a3],-[a3]
    sub.w d5,[a3]
    add.w d6,[$A,a3]
    bsr DrawDottedLines
    add.w d4,[2,a3]
    move.l [a3]+,[a3]
    add.w d5,[a3]
    move.l [a3]+,[a3]+
    sub.w d6,-[a3]
    bsr DrawDottedLines
    sub.w d3,-[a3]
    move.l [a3],-[a3]
    add.w d6,[2,a3]
    move.l [a3],-[a3]
    add.w d5,[a3]
    bsr DrawDottedLines
    addq.l #6,a7
    bra DrawDottedLines::Return
.endproc

;; Draws dotted lines from point to point. The pattern's start depends on the line's place, so that two lines at the
;; same place cancel each other when they are drawn by inverting.
;; In: a7 = the stack, with the return address, the number of the points, a word, and their address
.proc DrawDottedLines
    ; D3: the number of the point. D4: 1, the mask for its place. D5: the pattern.
    movem.l d3-d6/a3,-[a7]
    movea.l [$1A,a7],a3
    moveq #1,d3
    moveq #1,d4
    move.w #LINE_DOTS,d5
    bra TestPoint

    ; An upright line takes the place's column and line, and a level one its line, that of the left end.
    NextLine:
    move.w [a3]+,d0
    move.w [a3]+,d1
    cmp.w [a3],d0
    bne TestDirection
    eor.w d0,d1
    and.w d4,d1
    move.w d5,d0
    lsl.w d1,d0
    bra DrawIt
    TestDirection:
    blt TakeLine
    move.w [2,a3],d1
    TakeLine:
    and.w d4,d1
    move.w d5,d0
    lsl.w d1,d0
    DrawIt:
    move.w d0,-[a7]
    move.w #VDI_LINE_PATTERN,-[a7]
    CallGem CallVdiWithWord
    addq.l #4,a7
    pea [-4,a3]
    move.w #2,-[a7]
    CallGem VdiPolyline
    addq.l #6,a7
    addq.w #1,d3
    TestPoint:
    cmp.w [$18,a7],d3
    blt NextLine
    pea [VDI_LINE_PATTERN << 16 | $FFFF]
    CallGem CallVdiWithWord
    addq.l #4,a7

    ; The end of <DrawDottedCorners> too.
    Return:
    movem.l [a7]+,d3-d6/a3
    rts
.endproc
