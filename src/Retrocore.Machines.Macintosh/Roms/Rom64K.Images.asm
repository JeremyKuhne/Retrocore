; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's drawing of images and patterns ($407342-$407C89)
;;
;; <DrawImage> draws a rectangle of an image, or of a pattern, where three regions allow it. If all three are
;; rectangles, <CopyRectangle> does it without masks, a word at a time, with loops of longs for the most common cases.
;; Otherwise, the regions become a mask for each line, and it draws a long at a time through that.

;; The frame and the parameters of <CopyRectangle>, from A6.
.enum CopyFrame
    ;; The pattern as <ExpandPattern> writes it.
    EXPANDED = -64
    ;; The first line to copy, in the source's image: a word.
    FROM_LINE = -66
    ;; The same in the destination's.
    TO_LINE = -68
    ;; The bytes from a line to the next in the source, negative to go up: a word.
    FROM_ROW_BYTES = -70
    ;; The same in the destination.
    TO_ROW_BYTES = -72
    ;; The address of the source's line, at its first word.
    FROM_ADDRESS = -76
    ;; The same in the destination.
    TO_ADDRESS = -80
    ;; How many lines are left: a word.
    LINES = -82
    ;; How many words of the destination there are in a line after the first: a word.
    WORDS = -84
    ;; A5, which the copying changes.
    A5 = -88
    LOCALS = -88
    ;; The pattern.
    PATTERN = 8
    ;; The mode: a word.
    MODE = 12
    ;; The destination's rectangle.
    TO = 14
    ;; The source's rectangle, whose size doesn't count.
    FROM = 18
    ;; The destination's <BitMap>.
    TO_BITS = 22
    ;; The source's <BitMap>.
    FROM_BITS = 26
.endenum

;; The frame and the parameters of <DrawImage>, from A6.
.enum DrawFrame
    ;; The pattern as <ExpandPattern> writes it.
    EXPANDED = -64
    ;; A <RegionMask> of the first region.
    FIRST_MASK = -88
    ;; One of the second region.
    SECOND_MASK = -112
    ;; One of the third region.
    THIRD_MASK = -136
    ;; Where the registers are.
    STACK = -140
    ;; The part of the destination's rectangle that can be seen.
    SEEN = -148
    ;; Which of the regions aren't rectangles: a word, 2 for the first one, 4 for the second and 8 for the third.
    REGIONS = -150
    ;; The address of the line's mask: which points the regions allow.
    MASK = -154
    ;; The address of the mask's long that comes first.
    MASK_START = -158
    ;; The destination's column that a mask starts at: a word.
    ORIGIN = -160
    ;; How many longs a mask has, less 1: a word.
    MASK_LONGS = -162
    ;; The address of the destination's line.
    TO_ADDRESS = -166
    ;; The address of the source's line.
    FROM_ADDRESS = -170
    ;; The first line to draw: a word.
    FIRST_LINE = -172
    ;; The line after the last one, in the drawing's order: a word.
    END_LINE = -174
    ;; What to add to a line for the next, 1 or -1: a word.
    LINE_STEP = -176
    ;; What to add to an address for the next long, 4 or -4: a word.
    LONG_STEP = -178
    ;; The bytes from a line to the next in the source, negative to go up: a long.
    FROM_ROW_BYTES = -182
    ;; The same in the destination.
    TO_ROW_BYTES = -186
    ;; The line that is being drawn: a word.
    LINE = -188
    ;; The address of the loop for the mode.
    LOOP = -192
    ;; The source's rectangle for the part that can be seen, of which only the first two words are set.
    SEEN_FROM = -200
    ;; A5, which the drawing changes.
    A5 = -204
    ;; Not 0 if a mask has changed since the last line: a word.
    CHANGED = -206
    LOCALS = -206
    ;; A handle to the third region.
    THIRD = 8
    ;; A handle to the second region.
    SECOND = 12
    ;; A handle to the first region.
    FIRST = 16
    ;; The pattern.
    PATTERN = 20
    ;; The mode: a word.
    MODE = 24
    ;; The destination's rectangle.
    TO = 26
    ;; The source's rectangle, whose size doesn't count.
    FROM = 30
    ;; The destination's <BitMap>.
    TO_BITS = 34
    ;; The source's <BitMap>.
    FROM_BITS = 38
.endenum

;; Copies a rectangle of an image, or draws a pattern in it, with nothing that covers it. The two images can be the same
;; one, and then the lines and words go in the order in which none is written before it was read.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, 10(a7) = the destination's rectangle, 14(a7) = the
;;   source's, 18(a7) = the destination's <BitMap>, 22(a7) = the source's, a5 = where the address of <QuickDrawGlobals>
;;   is
;; Out: a7 = after the six
;; Keeps: d3-d7, a2-a6
.proc CopyRectangle
    link a6,#CopyFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    move.l a5,[CopyFrame::A5,a6]
    movea.l [CopyFrame::FROM,a6],a2
    movea.l [CopyFrame::TO,a6],a3
    movea.l [CopyFrame::FROM_BITS,a6],a4
    movea.l [CopyFrame::TO_BITS,a6],a5
    move.w [Rectangle::BOTTOM,a3],d0
    sub.w [a3],d0
    ble.w Done
    move.w d0,[CopyFrame::LINES,a6]
    moveq #2,d3 ; the step from a word to the next
    move.w [a2],d0
    sub.w [BitMap::BOUNDS,a4],d0
    move.w d0,[CopyFrame::FROM_LINE,a6]
    move.w [a3],d0
    sub.w [BitMap::BOUNDS,a5],d0
    move.w d0,[CopyFrame::TO_LINE,a6]
    move.w [BitMap::ROW_BYTES,a4],[CopyFrame::FROM_ROW_BYTES,a6]
    move.w [BitMap::ROW_BYTES,a5],[CopyFrame::TO_ROW_BYTES,a6]

    ; D7 inverts the source, or for a pattern it is the line's place in <CopyFrame::EXPANDED>, and D6 the pattern's
    ; long.
    clr.w d7
    move.w [CopyFrame::MODE,a6],d0
    btst #2,d0 ; <Mode::NOT>
    beq HasInversion
    not.w d7
    HasInversion:
    btst #3,d0 ; <Mode::PATTERN>
    beq CheckOverlap
    move.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    movea.l [CopyFrame::PATTERN,a6],a0
    lea [CopyFrame::EXPANDED,a6],a1
    movea.l [CopyFrame::A5,a6],a5
    jsr [ExpandPattern,pc]
    movea.l [CopyFrame::TO_BITS,a6],a5
    moveq #$0F,d7
    and.w [a3],d7
    lsl.w #2,d7
    move.l [CopyFrame::EXPANDED,a6,d7.w],d6
    bra FindDestination

    ; In one image, what goes down starts with the last line, and what goes to the right in its lines with the last
    ; word.
    CheckOverlap:
    move.l [a4],d0
    cmp.l [a5],d0
    bne FindSource
    move.w [CopyFrame::FROM_LINE,a6],d0
    cmp.w [CopyFrame::TO_LINE,a6],d0
    bgt FindSource
    blt GoUp
    move.w [Rectangle::LEFT,a2],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d0
    move.w [Rectangle::LEFT,a3],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d1
    cmp.w d1,d0
    bge FindSource
    neg.w d3
    bra FindSource
    GoUp:
    move.w [CopyFrame::LINES,a6],d0
    subq.w #1,d0
    add.w d0,[CopyFrame::FROM_LINE,a6]
    add.w d0,[CopyFrame::TO_LINE,a6]
    neg.w [CopyFrame::FROM_ROW_BYTES,a6]
    neg.w [CopyFrame::TO_ROW_BYTES,a6]

    ; D6 is how far to shift the source to the right, and A4 the source's word whose long from the word before gives the
    ; first word.
    FindSource:
    move.w [Rectangle::LEFT,a3],d6
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d6
    move.w [Rectangle::LEFT,a2],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d1
    sub.w d1,d6
    andi.w #$000F,d6
    move.w [CopyFrame::FROM_LINE,a6],d0
    mulu [BitMap::ROW_BYTES,a4],d0
    movea.l [a4],a4
    adda.l d0,a4
    add.w d6,d1
    asr.w #3,d1
    andi.w #$FFFE,d1
    adda.w d1,a4
    move.l a4,[CopyFrame::FROM_ADDRESS,a6]

    ; A5 is the first word, D4 a mask of the points in it, and D5 one of those in the last.
    FindDestination:
    move.w [Rectangle::LEFT,a3],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d1
    move.w [CopyFrame::TO_LINE,a6],d0
    mulu [BitMap::ROW_BYTES,a5],d0
    movea.l [a5],a5
    adda.l d0,a5
    move.w d1,d0
    asr.w #4,d1
    add.w d1,d1
    adda.w d1,a5
    move.l a5,[CopyFrame::TO_ADDRESS,a6]
    move.w d0,d1
    jsr [MaskFrom,pc]
    move.w d0,d4
    andi.w #$000F,d1
    move.w [Rectangle::RIGHT,a3],d0
    sub.w [Rectangle::LEFT,a3],d0
    ble.w Done
    add.w d1,d0
    move.w d0,d1
    jsr [MaskBefore,pc]
    move.w d0,d5
    asr.w #4,d1
    move.w d1,[CopyFrame::WORDS,a6]
    tst.w d3
    bpl HasOrder
    add.w d1,d1
    adda.w d1,a4
    move.l a4,[CopyFrame::FROM_ADDRESS,a6]
    adda.w d1,a5
    move.l a5,[CopyFrame::TO_ADDRESS,a6]
    exg d4,d5

    ; What needs neither the mode nor the shift is copied without them.
    HasOrder:
    move.w [CopyFrame::MODE,a6],d0
    bne FindWay
    tst.w d6
    bne FindWay
    tst.w [CopyFrame::WORDS,a6]
    ble FindWay
    lea [CopyForwardLine,pc],a1
    tst.w d3
    bpl DoLine
    lea [CopyBackward,pc],a1
    bra DoLine
    FindWay:
    andi.w #Mode::PATTERN | 3,d0
    move.w d0,d1
    andi.w #3,d0
    add.w d0,d1
    tst.w [CopyFrame::WORDS,a6]
    bne ManyWords
    addi.w #OneWordWays - Ways,d1
    ManyWords:
    lea [Ways,pc],a1
    adda.w [0,a1,d1.w],a1

    ; Each way starts with D1 as the first word's mask and D2 as how many words there are after it.
    DoLine:
    move.w d4,d1
    move.w [CopyFrame::WORDS,a6],d2
    jmp [a1]
    NextSource:
    movea.l [CopyFrame::FROM_ADDRESS,a6],a4
    adda.w [CopyFrame::FROM_ROW_BYTES,a6],a4
    move.l a4,[CopyFrame::FROM_ADDRESS,a6]
    bra NextDestination
    LineFilled:
    addq.w #4,d7
    andi.w #$003F,d7
    move.l [CopyFrame::EXPANDED,a6,d7.w],d6
    NextDestination:
    movea.l [CopyFrame::TO_ADDRESS,a6],a5
    adda.w [CopyFrame::TO_ROW_BYTES,a6],a5
    move.l a5,[CopyFrame::TO_ADDRESS,a6]
    subq.w #1,[CopyFrame::LINES,a6]
    bne DoLine
    Done:
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0016,a7
    jmp [a0]

    ;; The ways to do a line, for the modes from <Mode::COPY> to <Mode::CLEAR>, and for a pattern in them.
    Ways:
    WayFrom Ways, CopyWord
    WayFrom Ways, BlackenWord
    WayFrom Ways, InvertWord
    WayFrom Ways, WhitenWord
    WayFrom Ways, FillLine
    WayFrom Ways, FillBlackenWord
    WayFrom Ways, FillInvertLine
    WayFrom Ways, FillWhitenWord

    ;; The same for lines of one word.
    OneWordWays:
    WayFrom Ways, CopyLastWord
    WayFrom Ways, BlackenLastWord
    WayFrom Ways, InvertLastWord
    WayFrom Ways, WhitenLastWord
    WayFrom Ways, FillOneWord
    WayFrom Ways, FillBlackenLastWord
    WayFrom Ways, FillInvertLastWord
    WayFrom Ways, FillWhitenLastWord

    ; Copies from the last word to the first, with the longs between by themselves.
    CopyBackward:
    move.w [a4],d0
    adda.w d3,a4
    and.w d1,d0
    not.w d1
    and.w [a5],d1
    or.w d1,d0
    move.w d0,[a5]
    adda.w d3,a5
    moveq #-1,d1
    subq.w #1,d2
    beq CopyLastWord
    suba.w d3,a4
    suba.w d3,a5
    lsr.w #1,d2
    bcc NextBackward
    move.w -[a4],-[a5]
    subq.w #1,d2
    bra MoreBackward
    NextTwoBackward:
    move.l -[a4],-[a5]
    NextBackward:
    move.l -[a4],-[a5]
    subq.w #2,d2
    MoreBackward:
    bgt NextTwoBackward
    beq NextBackward
    adda.w d3,a4
    adda.w d3,a5
    bra CopyLastWord

    ; Copies from the first word on, with the longs between by themselves.
    CopyForwardLine:
    move.w [a4]+,d0
    and.w d1,d0
    not.w d1
    and.w [a5],d1
    or.w d1,d0
    move.w d0,[a5]+
    moveq #-1,d1
    subq.w #1,d2
    beq CopyLastWord
    lsr.w #1,d2
    bcc CopyLongs
    move.w [a4]+,[a5]+
    subq.w #1,d2
    bra MoreLongs
    NextTwoLongs:
    move.l [a4]+,[a5]+
    CopyLongs:
    move.l [a4]+,[a5]+
    subq.w #2,d2
    MoreLongs:
    bgt NextTwoLongs
    beq CopyLongs

    ; Any copying: takes each word through the shift, the inversion and the mask.
    CopyLastWord:
    and.w d5,d1
    CopyWord:
    move.l [-2,a4],d0
    adda.w d3,a4
    lsr.l d6,d0
    eor.w d7,d0
    and.w d1,d0
    not.w d1
    and.w [a5],d1
    or.w d1,d0
    move.w d0,[a5]
    adda.w d3,a5
    moveq #-1,d1
    subq.w #1,d2
    bgt CopyWord
    beq CopyLastWord
    bra.w NextSource

    ; Blackens where the source is black.
    BlackenLastWord:
    and.w d5,d1
    BlackenWord:
    move.l [-2,a4],d0
    adda.w d3,a4
    lsr.l d6,d0
    eor.w d7,d0
    and.w d1,d0
    or.w d0,[a5]
    adda.w d3,a5
    moveq #-1,d1
    subq.w #1,d2
    bgt BlackenWord
    beq BlackenLastWord
    bra.w NextSource

    ; Inverts where the source is black.
    InvertLastWord:
    and.w d5,d1
    InvertWord:
    move.l [-2,a4],d0
    adda.w d3,a4
    lsr.l d6,d0
    eor.w d7,d0
    and.w d1,d0
    eor.w d0,[a5]
    adda.w d3,a5
    moveq #-1,d1
    subq.w #1,d2
    bgt InvertWord
    beq InvertLastWord
    bra.w NextSource

    ; Whitens where the source is black.
    WhitenLastWord:
    and.w d5,d1
    WhitenWord:
    move.l [-2,a4],d0
    adda.w d3,a4
    lsr.l d6,d0
    eor.w d7,d0
    and.w d1,d0
    not.w d0
    and.w d0,[a5]
    adda.w d3,a5
    moveq #-1,d1
    subq.w #1,d2
    bgt WhitenWord
    beq WhitenLastWord
    bra.w NextSource

    ; Draws a pattern one word wide, all lines at once.
    FillOneWord:
    and.w d5,d1
    move.w d1,d5
    not.w d5
    move.w [CopyFrame::TO_ROW_BYTES,a6],d3
    move.w [CopyFrame::LINES,a6],d2
    NextFilledWord:
    and.w d1,d6
    move.w [a5],d0
    and.w d5,d0
    or.w d6,d0
    move.w d0,[a5]
    adda.w d3,a5
    addq.w #4,d7
    andi.w #$003F,d7
    move.w [CopyFrame::EXPANDED,a6,d7.w],d6
    subq.w #1,d2
    bne NextFilledWord
    bra.w Done

    ; Draws a pattern over what is there.
    FillLine:
    move.w d6,d0
    and.w d1,d0
    not.w d1
    and.w [a5],d1
    or.w d1,d0
    move.w d0,[a5]+
    moveq #-1,d1
    subq.w #1,d2
    beq FillLastWord
    lsr.w #1,d2
    bcc FillLongs
    move.w d6,[a5]+
    subq.w #1,d2
    bra MoreFilled
    NextTwoFilled:
    move.l d6,[a5]+
    FillLongs:
    move.l d6,[a5]+
    subq.w #2,d2
    MoreFilled:
    bgt NextTwoFilled
    beq FillLongs
    FillLastWord:
    and.w d5,d1
    and.w d1,d6
    not.w d1
    and.w [a5],d1
    or.w d1,d6
    move.w d6,[a5]+
    bra.w LineFilled

    ; Blackens where the pattern is black.
    FillBlackenLastWord:
    and.w d5,d1
    FillBlackenWord:
    move.w d6,d0
    and.w d1,d0
    or.w d0,[a5]+
    moveq #-1,d1
    subq.w #1,d2
    bgt FillBlackenWord
    beq FillBlackenLastWord
    bra.w LineFilled

    ; Inverts where the pattern is black.
    FillInvertLine:
    move.w d6,d0
    and.w d1,d0
    eor.w d0,[a5]+
    moveq #-1,d1
    subq.w #1,d2
    beq FillInvertLastWord
    lsr.w #1,d2
    bcc InvertLongs
    eor.w d6,[a5]+
    subq.w #1,d2
    bra MoreInverted
    NextTwoInverted:
    eor.l d6,[a5]+
    InvertLongs:
    eor.l d6,[a5]+
    subq.w #2,d2
    MoreInverted:
    bgt NextTwoInverted
    beq InvertLongs
    FillInvertLastWord:
    and.w d5,d1
    and.w d1,d6
    eor.w d6,[a5]+
    bra.w LineFilled

    ; Whitens where the pattern is black.
    FillWhitenLastWord:
    and.w d5,d1
    FillWhitenWord:
    move.w d6,d0
    and.w d1,d0
    not.w d0
    and.w d0,[a5]+
    moveq #-1,d1
    subq.w #1,d2
    bgt FillWhitenWord
    beq FillWhitenLastWord
    bra.w LineFilled
.endproc

;; Apple's copyright, which nothing uses.
DrawingCopyright:
    .byte "CopyRight 1983 Apple Computer Inc."

;; Copies an image, or draws a pattern, where a rectangle and three regions allow it.
;; In: 4(a7) = a handle to the third region, 8(a7) = one to the second, 12(a7) = one to the first, 16(a7) = the
;;   pattern's address, 20(a7) = the mode, a word, 22(a7) = the destination's rectangle, 26(a7) = the source's, 30(a7) =
;;   the destination's <BitMap>, 34(a7) = the source's, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the nine
;; Keeps: d0-d7, a2-a6
.proc DrawImage
    link a6,#DrawFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    move.l a7,[DrawFrame::STACK,a6]
    move.l a5,[DrawFrame::A5,a6]

    ; What the port's colors make of the mode.
    move.w [DrawFrame::MODE,a6],-[a7]
    move.l [DrawFrame::PATTERN,a6],-[a7]
    jsr [ColorPattern,pc]
    move.l [a7]+,[DrawFrame::PATTERN,a6]
    move.w [a7]+,[DrawFrame::MODE,a6]

    ; What can be seen: the rectangle in the image and in the three regions'.
    movea.l [DrawFrame::FIRST,a6],a1
    movea.l [a1],a1
    movea.l [DrawFrame::SECOND,a6],a2
    movea.l [a2],a2
    movea.l [DrawFrame::THIRD,a6],a3
    movea.l [a3],a3
    movea.l [DrawFrame::TO,a6],a4
    movea.l [DrawFrame::TO_BITS,a6],a5
    move.l a4,-[a7]
    pea [BitMap::BOUNDS,a5]
    pea [Region::BOX,a1]
    pea [Region::BOX,a2]
    pea [Region::BOX,a3]
    move.w #5,-[a7]
    pea [DrawFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    pea [DrawFrame::SEEN,a6]
    move.l [BitMap::BOUNDS,a5],-[a7]
    movea.l [DrawFrame::A5,a6],a5
    jsr [ShieldCursorTrap,pc]
    movea.l [DrawFrame::TO_BITS,a6],a5
    move.w #3 * RECTANGLE_REGION_BYTES,d0
    sub.w [a1],d0
    sub.w [a2],d0
    sub.w [a3],d0
    bne UseMask

    ; The source moves along with what was cut off at the top and the left.
    movea.l [DrawFrame::FROM,a6],a2
    lea [DrawFrame::SEEN_FROM,a6],a0
    move.w [DrawFrame::SEEN,a6],d0
    sub.w [a4],d0
    add.w [a2],d0
    move.w d0,[a0]
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [2,a4],d0
    add.w [Rectangle::LEFT,a2],d0
    move.w d0,[Rectangle::LEFT,a0]
    move.l [DrawFrame::FROM_BITS,a6],-[a7]
    move.l a5,-[a7]
    move.l a0,-[a7]
    pea [DrawFrame::SEEN,a6]
    move.w [DrawFrame::MODE,a6],-[a7]
    move.l [DrawFrame::PATTERN,a6],-[a7]
    movea.l [DrawFrame::A5,a6],a5
    jsr [CopyRectangle,pc]
    bra.w Drawn

    ; A mask starts at a word of the destination. All masks go on the stack.
    UseMask:
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d1
    andi.w #$FFF0,d1
    add.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d1
    move.w d1,[DrawFrame::ORIGIN,a6]
    move.w [DrawFrame::SEEN + Rectangle::RIGHT,a6],d0
    sub.w d1,d0
    lsr.w #5,d0
    move.w d0,[DrawFrame::MASK_LONGS,a6]
    NextMaskLong:
    clr.l -[a7]
    dbf d0,NextMaskLong
    move.l a7,[DrawFrame::MASK,a6]
    move.w #FIRST_LINE,[DrawFrame::FIRST_MASK + RegionMask::LINE,a6]
    move.w #FIRST_LINE,[DrawFrame::SECOND_MASK + RegionMask::LINE,a6]
    move.w #FIRST_LINE,[DrawFrame::THIRD_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[DrawFrame::FIRST_MASK + RegionMask::NEXT_LINE,a6]
    move.w #REGION_END,[DrawFrame::SECOND_MASK + RegionMask::NEXT_LINE,a6]
    move.w #REGION_END,[DrawFrame::THIRD_MASK + RegionMask::NEXT_LINE,a6]
    clr.w [DrawFrame::REGIONS,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a1]
    beq CheckSecond
    addq.w #2,[DrawFrame::REGIONS,a6]
    movea.l a1,a0
    lea [DrawFrame::FIRST_MASK,a6],a1
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [DrawFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [DrawFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    CheckSecond:
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    beq CheckThird
    addq.w #4,[DrawFrame::REGIONS,a6]
    movea.l a2,a0
    lea [DrawFrame::SECOND_MASK,a6],a1
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [DrawFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [DrawFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    CheckThird:
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq MasksStarted
    addq.w #8,[DrawFrame::REGIONS,a6]
    movea.l a3,a0
    lea [DrawFrame::THIRD_MASK,a6],a1
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [DrawFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [DrawFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]

    ; If only one region isn't a rectangle, its mask is the line's.
    MasksStarted:
    cmpi.w #2,[DrawFrame::REGIONS,a6]
    bne CheckOnlySecond
    move.l [DrawFrame::MASK,a6],[DrawFrame::FIRST_MASK + RegionMask::MASK,a6]
    bra MasksDone
    CheckOnlySecond:
    cmpi.w #4,[DrawFrame::REGIONS,a6]
    bne CheckOnlyThird
    move.l [DrawFrame::MASK,a6],[DrawFrame::SECOND_MASK + RegionMask::MASK,a6]
    bra MasksDone
    CheckOnlyThird:
    cmpi.w #8,[DrawFrame::REGIONS,a6]
    bne MasksDone
    move.l [DrawFrame::MASK,a6],[DrawFrame::THIRD_MASK + RegionMask::MASK,a6]
    MasksDone:
    move.w [DrawFrame::SEEN,a6],[DrawFrame::FIRST_LINE,a6]
    move.w [DrawFrame::SEEN + Rectangle::BOTTOM,a6],[DrawFrame::END_LINE,a6]
    move.w #1,[DrawFrame::LINE_STEP,a6]
    move.w #4,[DrawFrame::LONG_STEP,a6]
    move.w [BitMap::ROW_BYTES,a5],d0
    ext.l d0
    move.l d0,[DrawFrame::TO_ROW_BYTES,a6]
    move.l [DrawFrame::MASK,a6],[DrawFrame::MASK_START,a6]

    ; D7 inverts the source, or for a pattern it is the line's place in <DrawFrame::EXPANDED>, and D6 the pattern's
    ; long.
    clr.l d7
    move.w [DrawFrame::MODE,a6],d2
    bmi.w Drawn
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    andi.w #$000F,d2

    ; The mode, 0 to 3, or 8 to 11 for a pattern, becomes the place in the table.
    moveq #3,d0
    and.w d2,d0
    add.w d0,d2
    lea [Loops,pc],a0
    adda.w [0,a0,d2.w],a0
    move.l a0,[DrawFrame::LOOP,a6]
    btst #3,d2 ; <Mode::PATTERN>
    beq CheckOverlap
    move.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    movea.l [DrawFrame::PATTERN,a6],a0
    lea [DrawFrame::EXPANDED,a6],a1
    movea.l [DrawFrame::A5,a6],a5
    jsr [ExpandPattern,pc]
    movea.l [DrawFrame::TO_BITS,a6],a5
    moveq #$0F,d7
    and.w [DrawFrame::SEEN,a6],d7
    lsl.w #2,d7
    move.l [DrawFrame::EXPANDED,a6,d7.w],d6
    bra.w FindDestination

    ; In one image, what goes down starts with the last line, and what goes to the right in its lines with the last
    ; long.
    CheckOverlap:
    movea.l [DrawFrame::FROM,a6],a2
    movea.l [DrawFrame::FROM_BITS,a6],a3
    move.w [BitMap::ROW_BYTES,a3],d0
    ext.l d0
    move.l d0,[DrawFrame::FROM_ROW_BYTES,a6]
    move.l [a3],d0
    cmp.l [a5],d0
    bne FindSource
    move.w [a4],d0
    sub.w [BitMap::BOUNDS,a5],d0
    move.w [a2],d1
    sub.w [BitMap::BOUNDS,a5],d1
    sub.w d1,d0
    blt FindSource
    bgt GoUp
    move.w [2,a4],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d0
    move.w [Rectangle::LEFT,a2],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d1
    sub.w d1,d0
    ble FindSource
    neg.w [DrawFrame::LONG_STEP,a6]
    bra FindSource
    GoUp:
    neg.w [DrawFrame::LINE_STEP,a6]
    neg.l [DrawFrame::FROM_ROW_BYTES,a6]
    neg.l [DrawFrame::TO_ROW_BYTES,a6]
    move.w [DrawFrame::SEEN + Rectangle::BOTTOM,a6],[DrawFrame::FIRST_LINE,a6]
    subq.w #1,[DrawFrame::FIRST_LINE,a6]
    move.w [DrawFrame::SEEN,a6],[DrawFrame::END_LINE,a6]
    subq.w #1,[DrawFrame::END_LINE,a6]

    ; D6 is how far to shift the source to the right.
    FindSource:
    move.w [2,a4],d6
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d6
    move.w [Rectangle::LEFT,a2],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d1
    sub.w d1,d6
    andi.w #$000F,d6
    move.w [DrawFrame::FIRST_LINE,a6],d0
    sub.w [a4],d0
    add.w [a2],d0
    sub.w [BitMap::BOUNDS,a3],d0
    mulu [BitMap::ROW_BYTES,a3],d0
    movea.l [a3],a0
    adda.l d0,a0
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [2,a4],d0
    add.w [Rectangle::LEFT,a2],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    add.w d6,d0
    lsr.w #4,d0
    add.w d0,d0
    adda.w d0,a0
    move.l a0,[DrawFrame::FROM_ADDRESS,a6]
    FindDestination:
    move.w [DrawFrame::FIRST_LINE,a6],d0
    sub.w [BitMap::BOUNDS,a5],d0
    mulu [BitMap::ROW_BYTES,a5],d0
    movea.l [a5],a0
    adda.l d0,a0
    move.w [DrawFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a5],d0
    lsr.w #4,d0
    add.w d0,d0
    adda.w d0,a0
    move.l a0,[DrawFrame::TO_ADDRESS,a6]

    ; From right to left, all three start with the last long.
    tst.w [DrawFrame::LONG_STEP,a6]
    bpl StartLines
    move.w [DrawFrame::MASK_LONGS,a6],d0
    asl.w #2,d0
    ext.l d0
    add.l d0,[DrawFrame::TO_ADDRESS,a6]
    add.l d0,[DrawFrame::FROM_ADDRESS,a6]
    add.l d0,[DrawFrame::MASK_START,a6]
    StartLines:
    move.w [DrawFrame::FIRST_LINE,a6],[DrawFrame::LINE,a6]
    NextLine:
    jsr [MaskLine,pc]
    movea.l [DrawFrame::FROM_ADDRESS,a6],a3
    movea.l [DrawFrame::TO_ADDRESS,a6],a5
    movea.l [DrawFrame::MASK_START,a6],a4
    move.w [DrawFrame::MASK_LONGS,a6],d2
    movea.l [DrawFrame::LOOP,a6],a2
    jmp [a2]
    LineCopied:
    move.l [DrawFrame::FROM_ROW_BYTES,a6],d0
    add.l d0,[DrawFrame::FROM_ADDRESS,a6]
    bra CountLine
    LineFilled:
    addq.w #4,d7
    andi.w #$003F,d7
    move.l [DrawFrame::EXPANDED,a6,d7.w],d6
    CountLine:
    move.l [DrawFrame::TO_ROW_BYTES,a6],d0
    add.l d0,[DrawFrame::TO_ADDRESS,a6]
    move.w [DrawFrame::LINE,a6],d0
    add.w [DrawFrame::LINE_STEP,a6],d0
    move.w d0,[DrawFrame::LINE,a6]
    cmp.w [DrawFrame::END_LINE,a6],d0
    bne NextLine
    Drawn:
    movea.l [DrawFrame::A5,a6],a5
    jsr [ShowCursorTrap,pc]
    Done:
    movea.l [DrawFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0022,a7
    jmp [a0]

    ; Makes the mask for the line <DrawFrame::LINE>. If no region changes from the last line, it stays as it is.
    MaskLine:
    move.w [DrawFrame::REGIONS,a6],d0
    move.w [MaskWays,pc,d0.w],d0
    jmp [MaskWays,pc,d0.w]

    ;; Where <MaskLine> goes for each <DrawFrame::REGIONS>. The first one never comes: <CopyRectangle> does that.
    MaskWays:
    WayFrom MaskWays, Done
    WayFrom MaskWays, MaskFirst
    WayFrom MaskWays, MaskSecond
    WayFrom MaskWays, MaskFirstTwo
    WayFrom MaskWays, MaskThird
    WayFrom MaskWays, MaskOuterTwo
    WayFrom MaskWays, MaskLastTwo
    WayFrom MaskWays, MaskAll
    MaskFirst:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    rts
    MaskSecond:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    rts
    MaskThird:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    rts
    MaskFirstTwo:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,[DrawFrame::CHANGED,a6]
    lea [DrawFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[DrawFrame::CHANGED,a6]
    beq FirstTwoDone
    movea.l [DrawFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [DrawFrame::SECOND_MASK + RegionMask::MASK,a6],a1
    movea.l [DrawFrame::MASK,a6],a2
    move.w [DrawFrame::MASK_LONGS,a6],d1
    NextOfFirstTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfFirstTwo
    FirstTwoDone:
    rts
    MaskOuterTwo:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,[DrawFrame::CHANGED,a6]
    lea [DrawFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[DrawFrame::CHANGED,a6]
    beq OuterTwoDone
    movea.l [DrawFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [DrawFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    movea.l [DrawFrame::MASK,a6],a2
    move.w [DrawFrame::MASK_LONGS,a6],d1
    NextOfOuterTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfOuterTwo
    OuterTwoDone:
    rts
    MaskLastTwo:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,[DrawFrame::CHANGED,a6]
    lea [DrawFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[DrawFrame::CHANGED,a6]
    beq LastTwoDone
    movea.l [DrawFrame::SECOND_MASK + RegionMask::MASK,a6],a0
    movea.l [DrawFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    movea.l [DrawFrame::MASK,a6],a2
    move.w [DrawFrame::MASK_LONGS,a6],d1
    NextOfLastTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfLastTwo
    LastTwoDone:
    rts
    MaskAll:
    move.w [DrawFrame::LINE,a6],d0
    lea [DrawFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,[DrawFrame::CHANGED,a6]
    lea [DrawFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[DrawFrame::CHANGED,a6]
    lea [DrawFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[DrawFrame::CHANGED,a6]
    beq AllDone
    movea.l [DrawFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [DrawFrame::SECOND_MASK + RegionMask::MASK,a6],a1
    movea.l [DrawFrame::THIRD_MASK + RegionMask::MASK,a6],a2
    movea.l [DrawFrame::MASK,a6],a3
    move.w [DrawFrame::MASK_LONGS,a6],d1
    NextOfThree:
    move.l [a0]+,d0
    and.l [a1]+,d0
    and.l [a2]+,d0
    move.l d0,[a3]+
    dbf d1,NextOfThree
    AllDone:
    rts

    ;; The loops for the modes from <Mode::COPY> to <Mode::CLEAR>, and for a pattern in them.
    Loops:
    WayFrom Loops, CopyLong
    WayFrom Loops, BlackenLong
    WayFrom Loops, InvertLong
    WayFrom Loops, WhitenLong
    WayFrom Loops, FillLong
    WayFrom Loops, FillBlackenLong
    WayFrom Loops, FillInvertLong
    WayFrom Loops, FillWhitenLong

    ; Copies: A3 is the source, A4 the mask, A5 the destination, and D2 the longs left after this one. Each long takes
    ; two shifts.
    CopyLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3],d1
    adda.w [DrawFrame::LONG_STEP,a6],a3
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    move.l [a4],d1
    adda.w [DrawFrame::LONG_STEP,a6],a4
    and.l d1,d0
    not.l d1
    and.l [a5],d1
    or.l d1,d0
    move.l d0,[a5]
    adda.w [DrawFrame::LONG_STEP,a6],a5
    dbf d2,CopyLong
    bra.w LineCopied

    ; Blackens where the source is black.
    BlackenLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3],d1
    adda.w [DrawFrame::LONG_STEP,a6],a3
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a4],d0
    adda.w [DrawFrame::LONG_STEP,a6],a4
    or.l d0,[a5]
    adda.w [DrawFrame::LONG_STEP,a6],a5
    dbf d2,BlackenLong
    bra.w LineCopied

    ; Inverts where the source is black.
    InvertLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3],d1
    adda.w [DrawFrame::LONG_STEP,a6],a3
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a4],d0
    adda.w [DrawFrame::LONG_STEP,a6],a4
    eor.l d0,[a5]
    adda.w [DrawFrame::LONG_STEP,a6],a5
    dbf d2,InvertLong
    bra.w LineCopied

    ; Whitens where the source is black.
    WhitenLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3],d1
    adda.w [DrawFrame::LONG_STEP,a6],a3
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a4],d0
    adda.w [DrawFrame::LONG_STEP,a6],a4
    not.l d0
    and.l d0,[a5]
    adda.w [DrawFrame::LONG_STEP,a6],a5
    dbf d2,WhitenLong
    bra.w LineCopied

    ; Draws a pattern over what is there.
    FillLong:
    move.l d6,d0
    move.l [a4]+,d1
    and.l d1,d0
    not.l d1
    and.l [a5],d1
    or.l d1,d0
    move.l d0,[a5]+
    dbf d2,FillLong
    bra.w LineFilled

    ; Blackens where the pattern is black.
    FillBlackenLong:
    move.l d6,d0
    and.l [a4]+,d0
    or.l d0,[a5]+
    dbf d2,FillBlackenLong
    bra.w LineFilled

    ; Inverts where the pattern is black.
    FillInvertLong:
    move.l d6,d0
    and.l [a4]+,d0
    eor.l d0,[a5]+
    dbf d2,FillInvertLong
    bra.w LineFilled

    ; Whitens where the pattern is black.
    FillWhitenLong:
    move.l d6,d0
    and.l [a4]+,d0
    not.l d0
    and.l d0,[a5]+
    dbf d2,FillWhitenLong
    bra.w LineFilled
.endproc
