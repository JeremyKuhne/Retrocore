; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's copying of images to another size ($40D062-$40D8CF and $4177DE-$41804B)
;;
;; <StretchBits> makes each line of the source as wide as the destination, in memory. To make an image lower, lines that
;; go to the same one are put together, so that what is black in one of them stays; to make it higher, a line is drawn
;; more than once. The common factors have routines of their own to make a line wider or narrower, most of the wider
;; ones with tables of what a few points become.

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
    ;; The routine that makes a line as wide as the destination.
    WIDEN = -152
    ;; What it needs, a word: <WidenBy> how often each point comes, and <WidenAny> and <NarrowAny> a fraction.
    FACTOR = -154
    LOCALS = -154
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
    bra.w Done
    OtherSize:
    move.l d0,[StretchFrame::TO_SIZE,a6]
    move.l d1,[StretchFrame::FROM_SIZE,a6]
    jsr [ChooseWidening,pc]
    move.l a0,[StretchFrame::WIDEN,a6]
    move.w d0,[StretchFrame::FACTOR,a6]

    ; What the port's colors make of the mode. A pattern isn't stretched.
    move.w [StretchFrame::MODE,a6],-[a7]
    move.l [StretchFrame::PATTERN,a6],-[a7]
    jsr [ColorPattern,pc]
    move.l [a7]+,[StretchFrame::PATTERN,a6]
    move.w [a7]+,d2
    move.w d2,d3
    ror.w #4,d3 ; <Mode::PATTERN>
    bcs SameSize
    move.w d2,[StretchFrame::MODE,a6]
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
    move.w #REGION_END,d0
    move.w d0,[StretchFrame::FIRST_MASK + RegionMask::NEXT_LINE,a6]
    move.w d0,[StretchFrame::SECOND_MASK + RegionMask::NEXT_LINE,a6]
    move.w d0,[StretchFrame::THIRD_MASK + RegionMask::NEXT_LINE,a6]
    neg.w d0 ; above all lines
    move.w d0,[StretchFrame::FIRST_MASK + RegionMask::LINE,a6]
    move.w d0,[StretchFrame::SECOND_MASK + RegionMask::LINE,a6]
    move.w d0,[StretchFrame::THIRD_MASK + RegionMask::LINE,a6]
    moveq #RECTANGLE_REGION_BYTES,d7
    clr.w d5
    movea.l [StretchFrame::FIRST,a6],a0
    movea.l [a0],a0
    cmp.w [a0],d7
    beq CheckSecond
    addq.w #2,d5
    lea [StretchFrame::FIRST_MASK,a6],a1
    bsr StartMask
    CheckSecond:
    movea.l [StretchFrame::SECOND,a6],a0
    movea.l [a0],a0
    cmp.w [a0],d7
    beq CheckThird
    addq.w #4,d5
    lea [StretchFrame::SECOND_MASK,a6],a1
    bsr StartMask
    CheckThird:
    movea.l [StretchFrame::THIRD,a6],a0
    movea.l [a0],a0
    cmp.w [a0],d7
    beq MasksStarted
    addq.w #8,d5
    lea [StretchFrame::THIRD_MASK,a6],a1
    pea [MasksStarted,pc]
    StartMask:
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [StretchFrame::ORIGIN,a6],d2
    jmp [StartRegionMask,pc]
    MasksStarted:
    move.w d5,[StretchFrame::REGIONS,a6]

    ; Only rectangles: one mask serves for all lines.
    bne ChooseLoop
    movea.l [StretchFrame::MASK,a6],a0
    move.w [StretchFrame::SEEN + Rectangle::LEFT,a6],d3
    sub.w [StretchFrame::ORIGIN,a6],d3
    move.w [StretchFrame::SEEN + Rectangle::RIGHT,a6],d4
    sub.w [StretchFrame::ORIGIN,a6],d4
    jsr [InvertColumns,pc]
    ChooseLoop:
    .if SE_ROM
    moveq #0,d7
    .else
    clr.l d7
    .endif
    move.w [StretchFrame::MODE,a6],d2
    bmi.w Drawn
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    cmpi.w #7,d2
    bgt.w Drawn
    lea [LoopDistances,pc],a0
    move.b [0,a0,d2.w],d2
    suba.w d2,a0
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
    bcc Widen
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
    movea.l [StretchFrame::FROM_LINE,a6],a0
    movea.l [StretchFrame::TO_LINE,a6],a1
    move.w [StretchFrame::TO_LONGS,a6],d0
    lsl.w #2,d0
    lea [4,a1,d0.w],a2
    move.w [StretchFrame::FACTOR,a6],d4
    movea.l [StretchFrame::WIDEN,a6],a3
    jsr [a3]

    ; Draws the line, and once more while the balance isn't under 0.
    NextLine:
    move.w [StretchFrame::LINE,a6],d0
    cmp.w [StretchFrame::SEEN,a6],d0
    blt CountLine
    bsr.w MaskLine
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
    move.w [StretchFrame::LINE,a6],d0
    move.w [StretchFrame::REGIONS,a6],d1
    move.w [MaskWays,pc,d1.w],d1
    jmp [MaskWays,pc,d1.w]

    ;; Where <MaskLine> goes for each <StretchFrame::REGIONS>.
    MaskWays:
    WayFrom MaskWays, MaskDone
    WayFrom MaskWays, MaskFirst
    WayFrom MaskWays, MaskSecond
    WayFrom MaskWays, MaskFirstTwo
    WayFrom MaskWays, MaskThird
    WayFrom MaskWays, MaskOuterTwo
    WayFrom MaskWays, MaskLastTwo
    WayFrom MaskWays, MaskAll
    MaskFirst:
    lea [StretchFrame::FIRST_MASK,a6],a1
    bra MaskOne
    MaskSecond:
    lea [StretchFrame::SECOND_MASK,a6],a1
    bra MaskOne
    MaskThird:
    lea [StretchFrame::THIRD_MASK,a6],a1
    MaskOne:
    move.l [StretchFrame::MASK,a6],[RegionMask::MASK,a1]
    jmp [MaskRegionLine,pc]
    MaskFirstTwo:
    lea [StretchFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq MaskDone
    movea.l [StretchFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::SECOND_MASK + RegionMask::MASK,a6],a1
    bra Combine
    MaskOuterTwo:
    lea [StretchFrame::FIRST_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq MaskDone
    movea.l [StretchFrame::FIRST_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    bra Combine
    MaskLastTwo:
    lea [StretchFrame::SECOND_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d1,-[a7]
    lea [StretchFrame::THIRD_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    or.w [a7]+,d1
    beq MaskDone
    movea.l [StretchFrame::SECOND_MASK + RegionMask::MASK,a6],a0
    movea.l [StretchFrame::THIRD_MASK + RegionMask::MASK,a6],a1
    Combine:
    movea.l [StretchFrame::MASK,a6],a2
    move.w [StretchFrame::MASK_LONGS,a6],d1
    NextCombined:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextCombined
    MaskDone:
    rts
    MaskAll:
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

    ;; How far before this the loops for the modes from <Mode::COPY> to <Mode::CLEAR> are.
    LoopDistances:
    .byte LoopDistances - CopyLong, LoopDistances - BlackenLong
    .byte LoopDistances - InvertLong, LoopDistances - WhitenLong
.endproc

;; Chooses the routine that makes a line of a source as wide as the destination.
;; In: d0 = the destination's width, a word, d1 = the source's, a word
;; Out: d0 = <StretchFrame::FACTOR>, a word, a0 = the routine
;; Keeps: d2, d5-d7, a2-a7
.proc ChooseWidening
    lea [WidenNothing,pc],a0
    tst.w d0
    ble.w Return
    tst.w d1
    ble.w Return
    lea [WidenSame,pc],a0
    cmp.w d1,d0
    beq.w Return
    blt Narrower
    move.w d0,d3
    move.w d1,d4

    ; Wider: the source's width by the destination's, a fraction of 65536.
    clr.l -[a7]
    move.w d1,-[a7]
    move.w d0,-[a7]
    Trap FixRatio
    move.l [a7]+,d0
    lea [WidenTwice,pc],a0
    cmpi.w #$8000,d0 ; twice
    beq Return
    lea [WidenFourTimes,pc],a0
    cmpi.w #$4000,d0 ; 4 times
    beq Return
    lea [WidenEightTimes,pc],a0
    cmpi.w #$2000,d0 ; 8 times
    beq Return
    lea [WidenSixteenTimes,pc],a0
    cmpi.w #$1000,d0 ; 16 times
    beq Return
    lea [WidenHalfMore,pc],a0
    cmpi.w #$AAAA,d0 ; one and a half times
    beq Return
    lea [WidenThrice,pc],a0
    cmpi.w #$5555,d0 ; 3 times
    beq Return
    lea [WidenSixTimes,pc],a0
    cmpi.w #$2AAA,d0 ; 6 times
    beq Return

    ; Any other multiple of 8 has a routine too.
    ext.l d3
    divu d4,d3
    move.w d3,d1
    andi.l #$FFFF0007,d3
    bne NotEven
    move.w d1,d0
    lea [WidenBy,pc],a0
    rts
    NotEven:
    lea [WidenAny,pc],a0
    Return:
    rts

    ; Narrower: the destination's width by the source's.
    Narrower:
    clr.l -[a7]
    move.w d0,-[a7]
    move.w d1,-[a7]
    Trap FixRatio
    move.l [a7]+,d0
    lea [NarrowToHalf,pc],a0
    cmpi.w #$8000,d0 ; half
    beq Return
    lea [NarrowToQuarter,pc],a0
    cmpi.w #$4000,d0 ; a quarter
    beq Return
    lea [NarrowToThreeQuarters,pc],a0
    cmpi.w #$C000,d0 ; three quarters
    beq Return
    lea [NarrowAny,pc],a0
    bra Return
.endproc

;; Copies a line, as the routines after this do for other widths.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d0-d7, a2-a7
.proc WidenSame
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    cmpa.l a2,a1
    bcs WidenSame
    rts
.endproc

;; Copies a line, with four points to three: the two in the middle become one, which is black if either is.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d4-d7, a2-a7
.proc NarrowToThreeQuarters
    moveq #3,d3 ; adding the highest two bits carries if either of the two is set
    ror.l #2,d3
    clr.l -[a7]
    NextLong:
    move.l [a0]+,d0
    moveq #7,d2
    NextFour:
    add.l d0,d0
    addx.l d1,d1
    add.l d3,d0
    addx.l d1,d1
    lsl.l #3,d0
    addx.l d1,d1
    dbf d2,NextFour
    move.l d1,[a7]
    move.b [1,a7],[a1]+
    move.b [2,a7],[a1]+
    move.b [3,a7],[a1]+
    cmpa.l a2,a1
    bcs NextLong
    addq.w #4,a7
    rts
.endproc

;; Copies a line, with two points to one, which is black if either is.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d4-d7, a2-a7
.proc NarrowToHalf
    moveq #3,d3
    ror.l #2,d3
    NextLong:
    move.l [a0]+,d0
    moveq #7,d2
    NextFour:
    add.l d3,d0
    addx.w d1,d1
    lsl.l #2,d0
    add.l d3,d0
    addx.l d1,d1
    lsl.l #2,d0
    dbf d2,NextFour
    move.w d1,[a1]+
    cmpa.l a2,a1
    bcs NextLong
    rts
.endproc

;; Copies a line, with four points to one, which is black if any is.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d4-d7, a2-a7
.proc NarrowToQuarter
    move.l #$F0000000,d3
    NextLong:
    move.l [a0]+,d0
    moveq #7,d2
    NextFour:
    add.l d3,d0
    addx.l d1,d1
    lsl.l #4,d0
    dbf d2,NextFour
    move.b d1,[a1]+
    cmpa.l a2,a1
    bcs NextLong
    rts
.endproc

;; Copies a line, with two points to three: the second one comes twice.
;; In: d0 = less than 256, a word, a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d3-d7, a2-a7
.proc WidenHalfMore
    move.b [a0]+,d0
    move.w d0,d1
    lsr.b #4,d1
    move.b [FourToSix,pc,d1.w],d2
    lsl.l #6,d2
    andi.w #$000F,d0
    move.b [FourToSix,pc,d0.w],d2
    lsl.l #6,d2
    move.b [a0]+,d0
    move.w d0,d1
    lsr.b #4,d1
    move.b [FourToSix,pc,d1.w],d2
    lsl.l #6,d2
    andi.w #$000F,d0
    move.b [FourToSix,pc,d0.w],d2
    lsr.l #2,d2
    swap d2
    move.b d2,[a1]+
    swap d2
    move.w d2,d1
    ror.w #8,d1
    move.b d1,[a1]+
    move.b d2,[a1]+
    cmpa.l a2,a1
    bcs WidenHalfMore
    rts

    ;; What four points become, in the upper six bits.
    FourToSix:
    .byte $00, $0C, $10, $1C, $60, $6C, $70, $7C
    .byte $80, $8C, $90, $9C, $E0, $EC, $F0, $FC
.endproc

;; Copies a line, with each point twice.
;; In: d0 = less than 256, a word, a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d2-d7, a2-a7
.proc WidenTwice
    move.b [a0]+,d0
    move.w d0,d1
    lsr.b #4,d1
    move.b [FourToEight,pc,d1.w],[a1]+
    andi.w #$000F,d0
    move.b [FourToEight,pc,d0.w],[a1]+
    cmpa.l a2,a1
    bcs WidenTwice
    rts

    ;; What four points become.
    FourToEight:
    .byte $00, $03, $0C, $0F, $30, $33, $3C, $3F
    .byte $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF
.endproc

;; Copies a line, with each point three times.
;; In: d0 = less than 256, a word, a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d3-d7, a2-a7
.proc WidenThrice
    move.b [a0]+,d0
    move.w d0,d1
    move.w d0,d2
    lsr.b #5,d2
    move.b [FirstThree,pc,d2.w],[a1]+
    lsr.b #2,d1
    andi.w #$000F,d1
    move.b [MiddleFour,pc,d1.w],[a1]+
    andi.w #7,d0
    move.b [LastThree,pc,d0.w],[a1]+
    cmpa.l a2,a1
    bcs WidenThrice
    rts

    ;; The first byte of a source byte's three, by its first three points.
    FirstThree:
    .byte $00, $03, $1C, $1F, $E0, $E3, $FC, $FF

    ;; The second byte, by the third to the sixth point.
    MiddleFour:
    .byte $00, $01, $0E, $0F, $70, $71, $7E, $7F
    .byte $80, $81, $8E, $8F, $F0, $F1, $FE, $FF

    ;; The third byte, by the last three points.
    LastThree:
    .byte $00, $07, $38, $3F, $C0, $C7, $F8, $FF
.endproc

;; Copies a line, with each point four times.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d2-d7, a2-a7
.proc WidenFourTimes
    move.b [a0]+,d0
    move.w d0,d1
    andi.w #$00F0,d1
    lsr.w #3,d1
    move.w [FourToSixteen,pc,d1.w],[a1]+
    andi.w #$000F,d0
    add.w d0,d0
    move.w [FourToSixteen,pc,d0.w],[a1]+
    cmpa.l a2,a1
    bcs WidenFourTimes
    rts

    ;; What four points become.
    FourToSixteen:
    .dbyt $0000, $000F, $00F0, $00FF, $0F00, $0F0F, $0FF0, $0FFF
    .dbyt $F000, $F00F, $F0F0, $F0FF, $FF00, $FF0F, $FFF0, $FFFF
.endproc

;; Copies a line, with each point six times.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d2-d7, a2-a7
.proc WidenSixTimes
    move.b [a0]+,d0
    move.w d0,d1
    andi.w #$00E0,d1
    lsr.b #4,d1
    move.w [FirstThree,pc,d1.w],[a1]+
    move.w d0,d1
    andi.w #$003C,d1
    lsr.b #1,d1
    move.w [MiddleFour,pc,d1.w],[a1]+
    move.w d0,d1
    andi.w #7,d1
    add.w d1,d1
    move.w [LastThree,pc,d1.w],[a1]+
    cmpa.l a2,a1
    bcs WidenSixTimes
    rts

    ;; The first word of a source byte's three, by its first three points.
    FirstThree:
    .dbyt $0000, $000F, $03F0, $03FF, $FC00, $FC0F, $FFF0, $FFFF

    ;; The second word, by the third to the sixth point.
    MiddleFour:
    .dbyt $0000, $0003, $00FC, $00FF, $3F00, $3F03, $3FFC, $3FFF
    .dbyt $C000, $C003, $C0FC, $C0FF, $FF00, $FF03, $FFFC, $FFFF

    ;; The third word, by the last three points.
    LastThree:
    .dbyt $0000, $003F, $0FC0, $0FFF, $F000, $F03F, $FFC0, $FFFF
.endproc

;; Copies a line, with each point eight times.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d2-d7, a2-a7
.proc WidenEightTimes
    move.b [a0]+,d0
    move.w d0,d1
    andi.w #$00F0,d1
    lsr.w #2,d1
    move.l [FourToLong,pc,d1.w],[a1]+
    andi.w #$000F,d0
    lsl.w #2,d0
    move.l [FourToLong,pc,d0.w],[a1]+
    cmpa.l a2,a1
    bcs WidenEightTimes
    rts

    ;; What four points become.
    FourToLong:
    .byte $00, $00, $00, $00, $00, $00, $00, $FF, $00, $00, $FF, $00, $00, $00, $FF, $FF
    .byte $00, $FF, $00, $00, $00, $FF, $00, $FF, $00, $FF, $FF, $00, $00, $FF, $FF, $FF
    .byte $FF, $00, $00, $00, $FF, $00, $00, $FF, $FF, $00, $FF, $00, $FF, $00, $FF, $FF
    .byte $FF, $FF, $00, $00, $FF, $FF, $00, $FF, $FF, $FF, $FF, $00, $FF, $FF, $FF, $FF
.endproc

;; Copies a line, with each point sixteen times. In D0, a set bit after the word's points says when they are through.
;; In: a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d2-d7, a2-a7
.proc WidenSixteenTimes
    moveq #-1,d1
    move.w #$8000,d0
    NextPoint:
    add.w d0,d0
    bcc White
    bne Black
    move.w [a0]+,d0
    addx.w d0,d0
    bcs Black
    White:
    clr.w [a1]+
    cmpa.l a2,a1
    bcs NextPoint
    rts
    Black:
    move.w d1,[a1]+
    cmpa.l a2,a1
    bcs NextPoint
    rts
.endproc

;; Copies a line, with each point a multiple of 8 times.
;; In: d4 = how often, a word, a0 = the line, a1 = where it goes, a2 = the end of that
;; Keeps: d3, d5-d7, a2-a7
.proc WidenBy
    lsr.w #3,d4
    subq.w #1,d4
    move.w #$8000,d0
    NextPoint:
    add.w d0,d0
    bne HasPoint
    move.w [a0]+,d0
    addx.w d0,d0
    HasPoint:
    scs d1
    move.w d4,d2
    NextByte:
    move.b d1,[a1]+
    cmpa.l a2,a1
    dbhi d2,NextByte
    bls NextPoint
    bra WidenNothing
.endproc

;; Copies a line and makes it narrower. A point is black if any of the source's points for it is.
;; In: d4 = the new width by the old one, a fraction of 65536, a word, a0 = the line, a1 = where it goes, a2 = the end
;;   of that
;; Keeps: d4-d7, a2-a7
.proc NarrowAny
    ; D3 is how far the source's points are through the next one of the result, starting with half of the first, and D2
    ; that one's bit.
    clr.w d1
    move.w #$8000,d0
    move.w d0,d2
    move.w d4,d3
    lsr.w #1,d3
    NextPoint:
    add.w d0,d0
    bcc CountPoint
    bne Black
    move.w [a0]+,d0
    addx.w d0,d0
    bcc CountPoint
    Black:
    or.w d2,d1
    CountPoint:
    add.w d4,d3
    bcc NextPoint
    ror.w #1,d2
    bcc NextPoint
    move.w d1,[a1]+
    clr.w d1
    cmpa.l a2,a1
    bcs NextPoint
    rts
.endproc

;; Copies a line and makes it wider. A point comes as often as the result needs.
;; In: d4 = the old width by the new one, a fraction of 65536, a word, a0 = the line, a1 = where it goes, a2 = the end
;;   of that
;; Keeps: d4-d7, a2-a7
.proc WidenAny
    ; D3 is how far the result's points are through the source's next one, starting with half of the first, and D2 is
    ; the result's bit.
    clr.w d1
    move.w #$8000,d0
    move.w d0,d2
    move.w d4,d3
    lsr.w #1,d3
    NextPoint:
    add.w d0,d0
    bcc White
    bne Black
    move.w [a0]+,d0
    addx.w d0,d0
    bcc White
    bra Black
    CheckBlack:
    add.w d4,d3
    bcs NextPoint
    Black:
    or.w d2,d1
    ror.w #1,d2
    bcc CheckBlack
    move.w d1,[a1]+
    clr.w d1
    cmpa.l a2,a1
    bcs CheckBlack
    rts
    CheckWhite:
    add.w d4,d3
    bcs NextPoint
    White:
    ror.w #1,d2
    bcc CheckWhite
    move.w d1,[a1]+
    clr.w d1
    cmpa.l a2,a1
    bcs CheckWhite
.endproc

;; What <ChooseWidening> gives for a width of 0 or less.
WidenNothing:
    rts
