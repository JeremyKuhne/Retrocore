; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's copying of images to another size ($409E2C-$40A4DB)
;;
;; <StretchBits> makes each line of the source as wide as the destination, in memory. To make an image lower, lines that
;; go to the same one are put together, so that what is black in one of them stays; to make it higher, a line is drawn
;; more than once. <ChangeWidth> makes a line wider or narrower, with loops of their own for twice the width and a
;; third.

;; The parameters of <ChangeWidth>, from A6.
.enum ChangeWidthCall
    ;; The width of the line: a word.
    FROM_WIDTH = 8
    ;; The width to make: a word.
    TO_WIDTH = 10
    ;; How many longs there are to write, less 1: a word.
    TO_LONGS = 12
    ;; Where they go.
    TO = 14
    ;; The line.
    FROM = 18
.endenum

;; The frame and the parameters of <StretchBits>, from A6.
.enum StretchFrame
    ;; The height and the width of the destination's rectangle, a point.
    TO_SIZE = -4
    ;; The height and the width of the source's rectangle, a point.
    FROM_SIZE = -8
    ;; Over 0 once the source's lines so far reach the destination's line: a word. It grows by the destination's height
    ;; for each line of the source, and shrinks by the source's for each one of the destination.
    BALANCE = -12
    ;; The part of the destination's rectangle that can be seen.
    SEEN = -20
    ;; The source's line in memory.
    FROM_LINE = -24
    ;; The same as wide as the destination.
    TO_LINE = -28
    ;; How many longs <StretchFrame::FROM_LINE> has, less 1: a word.
    FROM_LONGS = -30
    ;; How many longs <StretchFrame::TO_LINE> has, less 1: a word.
    TO_LONGS = -32
    ;; A <RegionMask> of the first region.
    FIRST_MASK = -56
    ;; One of the second region.
    SECOND_MASK = -80
    ;; One of the third region.
    THIRD_MASK = -104
    ;; Where the registers are.
    STACK = -108
    ;; Which of the regions aren't rectangles: a word, 2 for the first one, 4 for the second and 8 for the third.
    REGIONS = -110
    ;; The address of the line's mask: which points the regions allow.
    MASK = -114
    ;; The destination's column that a mask starts at: a word.
    ORIGIN = -116
    ;; How many longs a mask has, less 1: a word.
    MASK_LONGS = -118
    ;; The address of the source's line.
    FROM_ADDRESS = -122
    ;; The address of the destination's line.
    TO_ADDRESS = -126
    ;; The bytes in a line of the source: a long.
    FROM_ROW_BYTES = -130
    ;; The bytes in a line of the destination: a long.
    TO_ROW_BYTES = -134
    ;; The end of the source's image, and one word more.
    FROM_END = -138
    ;; The destination's line that is being drawn: a word.
    LINE = -140
    ;; The address of the loop for the mode.
    LOOP = -144
    ;; What goes to <DrawImage> as a pattern's address: not set for an image, which needs none, and what <ColorPattern>
    ;; gives if the port's colors make the image all one color.
    PATTERN = -148
    LOCALS = -148
    ;; A handle to the third region.
    THIRD = 8
    ;; A handle to the second region.
    SECOND = 12
    ;; A handle to the first region.
    FIRST = 16
    ;; The mode: a word.
    MODE = 20
    ;; The destination's rectangle.
    TO = 22
    ;; The source's rectangle.
    FROM = 26
    ;; The destination's <BitMap>.
    TO_BITS = 30
    ;; The source's <BitMap>.
    FROM_BITS = 34
.endenum

;; Copies an image to another, as large as the destination's rectangle, where three regions allow it. With rectangles of
;; the same size, <DrawImage> does it.
;; In: 4(a7) = a handle to the third region, 8(a7) = one to the second, 12(a7) = one to the first, 16(a7) = the mode, a
;;   word, 18(a7) = the destination's rectangle, 22(a7) = the source's, 26(a7) = the destination's <BitMap>, 30(a7) =
;;   the source's, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the eight
;; Keeps: d0-d7, a1-a6
.proc StretchBits
    link a6,#StretchFrame::LOCALS
    movem.l d0-d7/a1-a4,-[a7]
    move.l a7,[StretchFrame::STACK,a6]
    movea.l [StretchFrame::TO,a6],a0
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    swap d0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    movea.l [StretchFrame::FROM,a6],a0
    move.w [Rectangle::BOTTOM,a0],d1
    sub.w [a0],d1
    swap d1
    move.w [Rectangle::RIGHT,a0],d1
    sub.w [Rectangle::LEFT,a0],d1
    cmp.l d0,d1
    bne OtherSize
    SameSize:
    move.l [StretchFrame::FROM_BITS,a6],-[a7]
    move.l [StretchFrame::TO_BITS,a6],-[a7]
    move.l [StretchFrame::FROM,a6],-[a7]
    move.l [StretchFrame::TO,a6],-[a7]
    move.w [StretchFrame::MODE,a6],-[a7]
    move.l [StretchFrame::PATTERN,a6],-[a7]
    move.l [StretchFrame::FIRST,a6],-[a7]
    move.l [StretchFrame::SECOND,a6],-[a7]
    move.l [StretchFrame::THIRD,a6],-[a7]
    jsr [DrawImage,pc]
    jmp [Done,pc]

    ; What the port's colors make of the mode. A pattern isn't stretched.
    OtherSize:
    move.w [StretchFrame::MODE,a6],-[a7]
    move.l [StretchFrame::PATTERN,a6],-[a7]
    jsr [ColorPattern,pc]
    move.l [a7]+,[StretchFrame::PATTERN,a6]
    move.w [a7]+,d2
    move.w d2,d3
    andi.w #Mode::PATTERN,d3
    bne SameSize
    move.w d2,[StretchFrame::MODE,a6]
    move.l d0,[StretchFrame::TO_SIZE,a6]
    move.l d1,[StretchFrame::FROM_SIZE,a6]
    movea.l [StretchFrame::TO_BITS,a6],a3
    move.l [StretchFrame::TO,a6],-[a7]
    pea [BitMap::BOUNDS,a3]
    movea.l [StretchFrame::FIRST,a6],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [StretchFrame::SECOND,a6],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [StretchFrame::THIRD,a6],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    move.w #5,-[a7]
    pea [StretchFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    pea [StretchFrame::SEEN,a6]
    move.l [BitMap::BOUNDS,a3],-[a7]
    jsr [ShieldCursorTrap,pc]
    movea.l [StretchFrame::TO,a6],a0 ; again, as they were
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    move.w d0,[StretchFrame::TO_SIZE + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w d0,[StretchFrame::TO_SIZE,a6]
    movea.l [StretchFrame::FROM,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    move.w d0,[StretchFrame::FROM_SIZE + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w d0,[StretchFrame::FROM_SIZE,a6]

    ; The memory for the lines goes on the stack.
    move.w [StretchFrame::FROM_SIZE + Point::ACROSS,a6],d0
    subq.w #1,d0
    lsr.w #5,d0
    move.w d0,[StretchFrame::FROM_LONGS,a6]
    clr.l -[a7]
    NextFromLong:
    clr.l -[a7]
    dbf d0,NextFromLong
    move.l a7,[StretchFrame::FROM_LINE,a6]
    move.w [StretchFrame::TO_SIZE + Point::ACROSS,a6],d0
    subq.w #1,d0
    lsr.w #5,d0
    move.w d0,[StretchFrame::TO_LONGS,a6]
    clr.l -[a7]
    clr.l -[a7]
    NextToLong:
    clr.l -[a7]
    dbf d0,NextToLong
    move.l a7,[StretchFrame::TO_LINE,a6]

    ; The masks, as in <DrawImage>.
    movea.l [StretchFrame::TO,a6],a0
    move.w [Rectangle::LEFT,a0],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d1
    andi.w #$FFF0,d1
    add.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d1
    move.w d1,[StretchFrame::ORIGIN,a6]
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d0
    sub.w d1,d0
    lsr.w #5,d0
    move.w d0,[StretchFrame::MASK_LONGS,a6]
    NextMaskLong:
    clr.l -[a7]
    dbf d0,NextMaskLong
    move.l a7,[StretchFrame::MASK,a6]
    move.w #FIRST_LINE,[StretchFrame::FIRST_MASK + RegionMask::LINE,a6]
    move.w #FIRST_LINE,[StretchFrame::SECOND_MASK + RegionMask::LINE,a6]
    move.w #FIRST_LINE,[StretchFrame::THIRD_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[StretchFrame::FIRST_MASK + RegionMask::NEXT_LINE,a6]
    move.w #REGION_END,[StretchFrame::SECOND_MASK + RegionMask::NEXT_LINE,a6]
    move.w #REGION_END,[StretchFrame::THIRD_MASK + RegionMask::NEXT_LINE,a6]
    clr.w [StretchFrame::REGIONS,a6]
    movea.l [StretchFrame::FIRST,a6],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    beq CheckSecond
    addq.w #2,[StretchFrame::REGIONS,a6]
    lea [StretchFrame::FIRST_MASK,a6],a1
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [StretchFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    CheckSecond:
    movea.l [StretchFrame::SECOND,a6],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    beq CheckThird
    addq.w #4,[StretchFrame::REGIONS,a6]
    lea [StretchFrame::SECOND_MASK,a6],a1
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [StretchFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    CheckThird:
    movea.l [StretchFrame::THIRD,a6],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    beq MasksStarted
    addq.w #8,[StretchFrame::REGIONS,a6]
    lea [StretchFrame::THIRD_MASK,a6],a1
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [StretchFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    MasksStarted:
    tst.w [StretchFrame::REGIONS,a6]

    ; Only rectangles: one mask serves for all lines.
    bne ChooseLoop
    movea.l [StretchFrame::MASK,a6],a0
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d3
    sub.w [StretchFrame::ORIGIN,a6],d3
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d4
    sub.w [StretchFrame::ORIGIN,a6],d4
    jsr [InvertColumns,pc]
    ChooseLoop:
    clr.l d7
    move.w [StretchFrame::MODE,a6],d2
    bmi.w Drawn
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    cmpi.w #7,d2
    bgt.w Drawn
    move.w d2,d0
    andi.w #3,d0
    add.w d0,d2
    lea [Loops,pc],a0
    adda.w [0,a0,d2.w],a0
    move.l a0,[StretchFrame::LOOP,a6]

    ; D5 is how far to shift the source to the right, so that a line in memory starts with the rectangle's first point.
    movea.l [StretchFrame::FROM_BITS,a6],a2
    move.w [BitMap::ROW_BYTES,a2],d0
    ext.l d0
    move.l d0,[StretchFrame::FROM_ROW_BYTES,a6]
    move.w [BitMap::BOUNDS + Rectangle::BOTTOM,a2],d1
    sub.w [BitMap::BOUNDS,a2],d1
    mulu d0,d1
    add.l [a2],d1
    addq.l #2,d1
    move.l d1,[StretchFrame::FROM_END,a6]
    movea.l [StretchFrame::FROM,a6],a0
    move.w [Rectangle::LEFT,a0],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a2],d1
    move.w d1,d5
    neg.w d5
    andi.w #$000F,d5
    move.w [a0],d0
    sub.w [BitMap::BOUNDS,a2],d0
    mulu [BitMap::ROW_BYTES,a2],d0
    movea.l [a2],a0
    adda.l d0,a0
    add.w d5,d1
    asr.w #4,d1
    adda.w d1,a0
    adda.w d1,a0
    move.l a0,[StretchFrame::FROM_ADDRESS,a6]

    ; D6 is how far the destination is from the start of a word.
    move.w [BitMap::ROW_BYTES,a3],d0
    ext.l d0
    move.l d0,[StretchFrame::TO_ROW_BYTES,a6]
    movea.l [StretchFrame::TO,a6],a0
    move.w [a0],[StretchFrame::LINE,a6]
    move.w [Rectangle::LEFT,a0],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a3],d1
    moveq #$0F,d6
    and.w d1,d6
    move.w [StretchFrame::SEEN,a6],d0
    sub.w [BitMap::BOUNDS,a3],d0
    mulu [BitMap::ROW_BYTES,a3],d0
    movea.l [a3],a0
    adda.l d0,a0
    asr.w #4,d1
    adda.w d1,a0
    adda.w d1,a0
    move.l a0,[StretchFrame::TO_ADDRESS,a6]

    ; Starts with half of the source's height, to round.
    move.w [StretchFrame::FROM_SIZE,a6],d0
    lsr.w #1,d0
    neg.w d0
    move.w d0,[StretchFrame::BALANCE,a6]
    NextFromLine:
    movea.l [StretchFrame::FROM_ADDRESS,a6],a0
    cmpa.l [StretchFrame::FROM_END,a6],a0
    bcc.w Drawn
    movea.l [StretchFrame::FROM_LINE,a6],a1
    move.w [StretchFrame::FROM_LONGS,a6],d1
    NextLong:
    move.l [-2,a0],d0
    lsr.l d5,d0
    move.w d0,[a1]+
    move.l [a0]+,d0
    lsr.l d5,d0
    move.w d0,[a1]+
    dbf d1,NextLong
    move.l [StretchFrame::FROM_ROW_BYTES,a6],d2
    add.l d2,[StretchFrame::FROM_ADDRESS,a6]
    move.w [StretchFrame::TO_SIZE,a6],d0
    add.w d0,[StretchFrame::BALANCE,a6]
    bgt Widen

    ; Lines that go to the same one of the destination are put together.
    AddLine:
    movea.l [StretchFrame::FROM_ADDRESS,a6],a0
    cmpa.l [StretchFrame::FROM_END,a6],a0
    bcc.w Widen
    movea.l [StretchFrame::FROM_LINE,a6],a1
    move.w [StretchFrame::FROM_LONGS,a6],d1
    NextAddedLong:
    move.l [-2,a0],d0
    lsr.l d5,d0
    or.w d0,[a1]+
    move.l [a0]+,d0
    lsr.l d5,d0
    or.w d0,[a1]+
    dbf d1,NextAddedLong
    add.l d2,[StretchFrame::FROM_ADDRESS,a6]
    move.w [StretchFrame::TO_SIZE,a6],d0
    add.w d0,[StretchFrame::BALANCE,a6]
    ble AddLine
    Widen:
    move.l [StretchFrame::FROM_LINE,a6],-[a7]
    move.l [StretchFrame::TO_LINE,a6],-[a7]
    move.w [StretchFrame::TO_LONGS,a6],-[a7]
    move.w [StretchFrame::TO_SIZE + Point::ACROSS,a6],-[a7]
    move.w [StretchFrame::FROM_SIZE + Point::ACROSS,a6],-[a7]
    jsr [ChangeWidth,pc]

    ; Draws the line, and once more while the balance isn't under 0.
    NextLine:
    move.w [StretchFrame::LINE,a6],d0
    cmp.w [StretchFrame::SEEN,a6],d0
    blt CountLine
    jsr [MaskLine,pc]
    movea.l [StretchFrame::TO_LINE,a6],a3
    movea.l [StretchFrame::TO_ADDRESS,a6],a4
    movea.l [StretchFrame::MASK,a6],a2
    move.w [StretchFrame::MASK_LONGS,a6],d2
    movea.l [StretchFrame::LOOP,a6],a0
    jmp [a0]
    LineDrawn:
    move.l [StretchFrame::TO_ROW_BYTES,a6],d0
    add.l d0,[StretchFrame::TO_ADDRESS,a6]
    CountLine:
    addq.w #1,[StretchFrame::LINE,a6]
    move.w [StretchFrame::LINE,a6],d0
    cmp.w [StretchFrame::SEEN + Rectangle::BOTTOM,a6],d0
    beq Drawn
    move.w [StretchFrame::FROM_SIZE,a6],d0
    sub.w d0,[StretchFrame::BALANCE,a6]
    bge NextLine
    bra.w NextFromLine
    Drawn:
    jsr [ShowCursorTrap,pc]
    Done:
    movea.l [StretchFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$001E,a7
    jmp [a0]

    ; Makes the mask for the line, as in <DrawImage>.
    MaskLine:
    move.w [StretchFrame::REGIONS,a6],d0
    move.w [MaskWays,pc,d0.w],d0
    jmp [MaskWays,pc,d0.w]

    ;; Where <MaskLine> goes for each <StretchFrame::REGIONS>.
    MaskWays:
    WayFrom MaskWays, HasMask
    WayFrom MaskWays, MaskFirst
    WayFrom MaskWays, MaskSecond
    WayFrom MaskWays, MaskFirstTwo
    WayFrom MaskWays, MaskThird
    WayFrom MaskWays, MaskOuterTwo
    WayFrom MaskWays, MaskLastTwo
    WayFrom MaskWays, MaskAll
    HasMask:
    rts
    MaskFirst:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::FIRST_MASK,a6],a1
    move.l [StretchFrame::MASK,a6],[RegionMask::MASK,a1]
    jsr [MaskRegionLine,pc]
    rts
    MaskSecond:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::SECOND_MASK,a6],a1
    move.l [StretchFrame::MASK,a6],[RegionMask::MASK,a1]
    jsr [MaskRegionLine,pc]
    rts
    MaskThird:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::THIRD_MASK,a6],a1
    move.l [StretchFrame::MASK,a6],[RegionMask::MASK,a1]
    jsr [MaskRegionLine,pc]
    rts
    MaskFirstTwo:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq FirstTwoDone
    movea.l [StretchFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::SECOND_MASK + RegionMask::MASK,a6],a1
    movea.l [StretchFrame::MASK,a6],a2
    move.w [StretchFrame::MASK_LONGS,a6],d1
    NextOfFirstTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfFirstTwo
    FirstTwoDone:
    rts
    MaskOuterTwo:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq OuterTwoDone
    movea.l [StretchFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    movea.l [StretchFrame::MASK,a6],a2
    move.w [StretchFrame::MASK_LONGS,a6],d1
    NextOfOuterTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfOuterTwo
    OuterTwoDone:
    rts
    MaskLastTwo:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq LastTwoDone
    movea.l [StretchFrame::SECOND_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    movea.l [StretchFrame::MASK,a6],a2
    move.w [StretchFrame::MASK_LONGS,a6],d1
    NextOfLastTwo:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextOfLastTwo
    LastTwoDone:
    rts
    MaskAll:
    move.w [StretchFrame::LINE,a6],d0
    lea [StretchFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w d1,[a7]
    lea [StretchFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq AllDone
    movea.l [StretchFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::SECOND_MASK + RegionMask::MASK,a6],a1
    movea.l [StretchFrame::THIRD_MASK + RegionMask::MASK,a6],a2
    movea.l [StretchFrame::MASK,a6],a3
    move.w [StretchFrame::MASK_LONGS,a6],d1
    NextOfThree:
    move.l [a0]+,d0
    and.l [a1]+,d0
    and.l [a2]+,d0
    move.l d0,[a3]+
    dbf d1,NextOfThree
    AllDone:
    rts

    ;; The loops for the modes from <Mode::COPY> to <Mode::CLEAR>.
    Loops:
    WayFrom Loops, CopyLong
    WayFrom Loops, BlackenLong
    WayFrom Loops, InvertLong
    WayFrom Loops, WhitenLong

    ; Copies: A3 is the source, A2 the mask, A4 the destination, and D2 the longs left. Each long takes two shifts.
    CopyLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3]+,d1
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    move.l [a2]+,d1
    and.l d1,d0
    not.l d1
    and.l [a4],d1
    or.l d1,d0
    move.l d0,[a4]+
    dbf d2,CopyLong
    bra.w LineDrawn

    ; Blackens where the source is black.
    BlackenLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3]+,d1
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a2]+,d0
    or.l d0,[a4]+
    dbf d2,BlackenLong
    bra.w LineDrawn

    ; Inverts where the source is black.
    InvertLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3]+,d1
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a2]+,d0
    eor.l d0,[a4]+
    dbf d2,InvertLong
    bra.w LineDrawn

    ; Whitens where the source is black.
    WhitenLong:
    move.l [-2,a3],d0
    lsr.l d6,d0
    swap d0
    move.l [a3]+,d1
    lsr.l d6,d1
    move.w d1,d0
    eor.l d7,d0
    and.l [a2]+,d0
    not.l d0
    and.l d0,[a4]+
    dbf d2,WhitenLong
    bra.w LineDrawn
.endproc

;; Inverts points in a line of an image.
;; In: d3 = the first one's column, a word, d4 = the column after the last, a word, a0 = the line, from column 0 on
;; Out: a0 = the word of the column after the last
;; Keeps: d1-d2, d7, a1-a7
.proc InvertColumns
    move.w d3,d0
    jsr [MaskFrom,pc]
    move.w d0,d5
    move.w d4,d0
    jsr [MaskBefore,pc]
    move.w d0,d6
    asr.w #4,d3
    adda.w d3,a0
    adda.w d3,a0
    asr.w #4,d4
    sub.w d3,d4
    bgt MoreWords

    ; All in one word.
    and.w d5,d6
    eor.w d6,[a0]
    rts
    MoreWords:
    eor.w d5,[a0]+
    bra CountWords
    NextLong:
    not.l [a0]+
    CountWords:
    subq.w #2,d4
    bgt NextLong
    blt LastWord
    not.w [a0]+
    LastWord:
    eor.w d6,[a0]
    rts
.endproc

;; Copies a line and makes it wider or narrower. Narrower, a point is black if any of the source's points for it is.
;; In: 4(a7) = the line's width, a word, 6(a7) = the new width, a word, 8(a7) = how many longs there are to write, less
;;   1, a word, 10(a7) = where they go, 14(a7) = the line
;; Out: a7 = after the five
;; Keeps: d0-d7, a1-a6
.proc ChangeWidth
    link a6,#0
    movem.l d0-d7/a1-a4,-[a7]
    move.w [ChangeWidthCall::TO_WIDTH,a6],d3
    beq.w Done
    move.w [ChangeWidthCall::FROM_WIDTH,a6],d4
    beq.w Done
    movea.l [ChangeWidthCall::FROM,a6],a0
    movea.l [ChangeWidthCall::TO,a6],a1
    move.w [ChangeWidthCall::TO_LONGS,a6],d0
    addq.w #1,d0
    lsl.w #2,d0
    movea.l a1,a3 ; becomes the end of what is written
    adda.w d0,a3
    move.w d3,d0
    sub.w d4,d0
    bne OtherWidth
    NextSame:
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    cmpa.l a3,a1
    bcs NextSame
    bra.w Done
    OtherWidth:
    bgt.w Wider
    add.w d3,d0
    add.w d3,d0
    beq Third
    bra.w AnyWidth

    ; To a third: 24 points become 8. Adding the highest three bits carries if any of the three is set.
    Third:
    move.l #7 << 29,d7
    NextThreeBytes:
    move.b [a0]+,d0
    lsl.l #8,d0
    move.b [a0]+,d0
    lsl.l #8,d0
    move.b [a0]+,d0
    lsl.l #8,d0
    moveq #8 - 1,d2
    NextThree:
    add.l d7,d0
    addx.w d1,d1
    lsl.l #3,d0
    dbf d2,NextThree
    move.b d1,[a1]+
    cmpa.l a3,a1
    bcs NextThreeBytes
    bra.w Done
    Wider:
    sub.w d4,d0
    beq.w Twice
    bra.w AnyWidth
    Twice:
    move.b [a0]+,d0
    move.w d0,d1
    lsr.b #4,d1
    move.b [FourToEight,pc,d1.w],[a1]+
    andi.w #$000F,d0
    move.b [FourToEight,pc,d0.w],[a1]+
    cmpa.l a3,a1
    bcs Twice
    bra.w Done

    ;; What four points become.
    FourToEight:
    .dbyt $0003, $0C0F, $3033, $3C3F, $C0C3, $CCCF, $F0F3, $FCFF

    ; Any other width: D2 is how far the result's points are through the source's next one, starting with half of the
    ; first. D0 has the source's points left, and D1 the result's, each with a set bit that comes out of the long when
    ; it is empty or full.
    AnyWidth:
    move.l #1 << 31,d0
    moveq #1,d1
    move.w d4,d2
    lsr.w #1,d2
    neg.w d2
    NextPoint:
    add.l d0,d0
    bcc White
    bne CountBlack
    move.l [a0]+,d0 ; that was the bit after the last point
    addx.l d0,d0
    bcs CountBlack
    White:
    add.w d3,d2
    blt NextPoint
    clr.w d5
    bra Write

    ; The points that go with a black one don't count.
    SkipPoint:
    add.l d0,d0
    bne CountBlack
    move.l [a0]+,d0
    addx.l d0,d0
    CountBlack:
    add.w d3,d2
    blt SkipPoint
    moveq #1,d5
    Write:
    add.l d1,d1
    bcc AddPoint
    add.w d5,d1
    move.l d1,[a1]+
    cmpa.l a3,a1
    bcc.w Done
    moveq #1,d1
    bra CountPoint
    AddPoint:
    add.w d5,d1
    CountPoint:
    sub.w d4,d2
    bgt Write
    bra NextPoint
    Done:
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000E,a7
    jmp [a0]
.endproc
