; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's calls for images, masks, scrolling and packed data ($40C8CC-$40D061 and
;; $417048-$4177DD)
;;
;; A call to copy an image goes to the port's own routine, or to <StdBits>, if the image is copied to the port's.
;; *Inside Macintosh*, Volumes III (INSIDEMAC3) and IV (INSIDEMAC4), list the calls.

;; The least bytes of a line that <StdBits> packs in a picture.
LEAST_PACKED_BYTES = 8

;; The frame and the parameters of <StdBits>, from A6.
.enum StdBitsFrame
    ;; The image as it goes in the picture, a <BitMap>: only the lines and the bytes that are drawn.
    KEPT_BITS = -14
    ;; A line's packed data.
    PACKED = -270
    ;; Where the line is.
    LINE = -274
    ;; Where the next packed byte goes.
    NEXT_PACKED = -278
    LOCALS = -278
    ;; A handle to a region of what to draw, or 0 for all.
    REGION = 8
    ;; The mode: a word.
    MODE = 12
    ;; The destination's rectangle.
    TO = 14
    ;; The source's rectangle.
    FROM = 18
    ;; The source's <BitMap>.
    FROM_BITS = 22
.endenum

;; The parameters of <CopyBits>, from A6.
.enum CopyBitsCall
    ;; A handle to a region of what to draw, or 0 for all.
    REGION = 8
    ;; The mode: a word.
    MODE = 12
    ;; The destination's rectangle.
    TO = 14
    ;; The source's rectangle.
    FROM = 18
    ;; The destination's <BitMap>.
    TO_BITS = 22
    ;; The source's <BitMap>.
    FROM_BITS = 26
.endenum

;; The frame and the parameters of <CopyMask>, from A6.
.enum CopyMaskFrame
    ;; The part of the destination's rectangle that can be seen.
    SEEN = -8
    ;; A handle to the clipping region, or to one of all points.
    CLIP = -12
    ;; A handle to the visible region, or to one of all points.
    VISIBLE = -16
    ;; A <RegionMask> of the clipping region.
    CLIP_MASK = -40
    ;; One of the visible region.
    VISIBLE_MASK = -64
    ;; The destination's column that a mask starts at: a word.
    ORIGIN = -66
    ;; The address of the source's line.
    FROM_ADDRESS = -70
    ;; The address of the mask's line.
    MASK_ADDRESS = -74
    ;; The address of the destination's line.
    TO_ADDRESS = -78
    ;; The bytes in a line of the source: a long.
    FROM_ROW_BYTES = -82
    ;; The bytes in a line of the mask: a long.
    MASK_ROW_BYTES = -86
    ;; The bytes in a line of the destination: a long.
    TO_ROW_BYTES = -90
    ;; Where the registers are.
    STACK = -94
    LOCALS = -94
    ;; The destination's rectangle.
    TO = 8
    ;; The mask's rectangle, whose size doesn't count.
    MASK_FROM = 12
    ;; The source's rectangle, whose size doesn't count.
    FROM = 16
    ;; The destination's <BitMap>.
    TO_BITS = 20
    ;; The mask's <BitMap>.
    MASK_BITS = 24
    ;; The source's <BitMap>.
    FROM_BITS = 28
.endenum

;; The frame and the parameters of <SeedFill> and <CalcMask>, from A6. <SeedFrame::OUTSIDE>, and for <CalcMask>
;; <SeedFrame::SEED> too, is what those put there.
.enum SeedFrame
    ;; The bytes from the end of a line of the result to the next one: a word.
    TO_GAP = -2
    ;; Where the registers are.
    STACK = -6
    LOCALS = -6
    ;; What is outside the image: 0 if the filling comes from there, or -1.
    OUTSIDE = 8
    ;; The point to fill from, or a negative line for none.
    SEED = 12
    ;; The words of a line to do: a word.
    WORDS = 16
    ;; How many lines there are: a word.
    LINES = 18
    ;; The bytes from a line of the result to the next: a word.
    TO_ROW_BYTES = 20
    ;; The bytes from a line of the image to the next: a word.
    FROM_ROW_BYTES = 22
    ;; Where the result goes.
    TO = 24
    ;; The image.
    FROM = 28
.endenum

;; The frame and the parameters of <ScrollRect>, from A6.
.enum ScrollFrame
    ;; Where what goes in the rectangle comes from.
    FROM = -8
    LOCALS = -8
    ;; A handle to the region for what is left empty.
    UPDATE = 8
    ;; How far down and across, two words.
    DISTANCES = 12
    ;; The rectangle.
    RECTANGLE = 16
.endenum

;; The parameters of <PackBits> and <UnpackBits>, from A7.
.enum PackCall
    ;; How many bytes there are to pack, or to get: a word.
    COUNT = 4
    ;; Where the address that they go to is.
    TO = 6
    ;; Where the address that they come from is.
    FROM = 10
.endenum

;; Copies an image, or a part of it, to the current port: the StdBits trap. If a picture is kept, the part goes in it.
;; In: 4(a7) = a handle to a region of what to draw, or 0 for all, 8(a7) = the mode, a word, 10(a7) = the destination's
;; rectangle, 14(a7) = the source's, 18(a7) = the source's <BitMap>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the five
;; Keeps: d3-d7, a2-a6
.proc StdBits
    link a6,#StdBitsFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    jsr [KeepPort,pc]
    ble.w Draw
    moveq #LEAST_PACKED_BYTES,d6 ; a rectangle's bytes, too

    ; A3 is the source, D4 its bytes in a line. Cuts off what is outside the rectangle: whole lines, and whole bytes in
    ; them.
    movea.l [StdBitsFrame::FROM_BITS,a6],a0
    lea [StdBitsFrame::KEPT_BITS,a6],a1
    movea.l [a0],a3
    move.w [BitMap::ROW_BYTES,a0],d4
    move.l [BitMap::BOUNDS,a0],[BitMap::BOUNDS,a1]
    move.l [BitMap::BOUNDS + Rectangle::BOTTOM,a0],[BitMap::BOUNDS + Rectangle::BOTTOM,a1]
    movea.l [StdBitsFrame::FROM,a6],a0
    move.w [a0],d0
    sub.w [BitMap::BOUNDS,a1],d0
    ble HasTop
    add.w d0,[BitMap::BOUNDS,a1]
    mulu d4,d0
    adda.l d0,a3
    HasTop:
    move.w [Rectangle::BOTTOM,a0],d0
    cmp.w [BitMap::BOUNDS + Rectangle::BOTTOM,a1],d0
    bge HasBottom
    move.w d0,[BitMap::BOUNDS + Rectangle::BOTTOM,a1]
    HasBottom:
    move.w [Rectangle::LEFT,a0],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a1],d0
    ble HasLeft
    lsr.w #3,d0
    adda.w d0,a3
    lsl.w #3,d0
    add.w d0,[BitMap::BOUNDS + Rectangle::LEFT,a1]
    HasLeft:
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a1],d0
    addq.w #7,d0
    lsr.w #3,d0
    lsl.w #3,d0
    add.w [BitMap::BOUNDS + Rectangle::LEFT,a1],d0
    cmp.w [BitMap::BOUNDS + Rectangle::RIGHT,a1],d0
    bge HasRight
    move.w d0,[BitMap::BOUNDS + Rectangle::RIGHT,a1]

    ; D5 is the bytes of a line in the picture, a whole number of words.
    HasRight:
    move.w [BitMap::BOUNDS + Rectangle::RIGHT,a1],d5
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a1],d5
    addi.w #15,d5
    lsr.w #4,d5
    ble.w Kept
    add.w d5,d5
    move.w d5,[BitMap::ROW_BYTES,a1]
    move.b #PictureCode::IMAGE,-[a7]
    tst.l [StdBitsFrame::REGION,a6]
    beq HasRegionCode
    addq.b #1,[a7] ; with a region
    HasRegionCode:
    cmp.w d6,d5
    blt KeepCode
    addq.b #PictureCode::PACKED_IMAGE - PictureCode::IMAGE,[a7]
    KeepCode:
    jsr [KeepStackByte,pc]
    pea [StdBitsFrame::KEPT_BITS + BitMap::ROW_BYTES,a6]
    move.w #BIT_MAP_BYTES - BitMap::ROW_BYTES,-[a7]
    jsr [KeepData,pc]
    move.l [StdBitsFrame::FROM,a6],-[a7]
    move.w d6,-[a7]
    jsr [KeepData,pc]
    move.l [StdBitsFrame::TO,a6],-[a7]
    move.w d6,-[a7]
    jsr [KeepData,pc]
    move.w [StdBitsFrame::MODE,a6],-[a7]
    jsr [KeepWord,pc]
    tst.l [StdBitsFrame::REGION,a6]
    beq KeepLines
    move.l [StdBitsFrame::REGION,a6],-[a7]
    jsr [KeepBlock,pc]
    KeepLines:
    lea [StdBitsFrame::KEPT_BITS,a6],a2
    move.w [BitMap::BOUNDS + Rectangle::BOTTOM,a2],d7
    sub.w [BitMap::BOUNDS,a2],d7
    cmp.w d6,d5
    blt CountLine
    bra CountPacked

    ; Each packed line has its length before it, a byte.
    NextPacked:
    move.l a3,[StdBitsFrame::LINE,a6]
    lea [StdBitsFrame::PACKED,a6],a0
    move.l a0,[StdBitsFrame::NEXT_PACKED,a6]
    pea [StdBitsFrame::LINE,a6]
    pea [StdBitsFrame::NEXT_PACKED,a6]
    move.w d5,-[a7]
    jsr [PackBits,pc]
    move.l [StdBitsFrame::NEXT_PACKED,a6],d6
    lea [StdBitsFrame::PACKED,a6],a0
    sub.l a0,d6
    move.b d6,-[a7]
    jsr [KeepStackByte,pc]
    pea [StdBitsFrame::PACKED,a6]
    move.w d6,-[a7]
    jsr [KeepData,pc]
    adda.w d4,a3
    CountPacked:
    dbf d7,NextPacked
    bra Kept
    NextLine:
    move.l a3,-[a7]
    move.w d5,-[a7]
    jsr [KeepData,pc]
    adda.w d4,a3
    CountLine:
    dbf d7,NextLine
    Kept:
    movea.l [a4],a3
    Draw:
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt Done
    move.l [StdBitsFrame::FROM_BITS,a6],-[a7]
    pea [DrawingPort::BITS,a3]
    move.l [StdBitsFrame::FROM,a6],-[a7]
    move.l [StdBitsFrame::TO,a6],-[a7]
    move.w [StdBitsFrame::MODE,a6],-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    move.l [StdBitsFrame::REGION,a6],-[a7]
    bne HasRegion
    move.l [QuickDrawGlobals::WIDE_REGION,a4],[a7]
    HasRegion:
    jsr [StretchBits,pc]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0012,a7
    jmp [a0]
.endproc

;; Copies an image, or a part of it, and makes it larger or smaller to fit: the CopyBits trap.
;; In: 4(a7) = a handle to a region of what to draw, or 0 for all, 8(a7) = the mode, a word, 10(a7) = the destination's
;; rectangle, 14(a7) = the source's, 18(a7) = the destination's <BitMap>, 22(a7) = the source's, a5 = where the address
;; of <QuickDrawGlobals> is
;; Out: a7 = after the six
;; Keeps: d3-d7, a2-a6
.proc CopyBits
    link a6,#0
    movem.l d6-d7/a2-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    movea.l [CopyBitsCall::FROM_BITS,a6],a2
    move.l [a2],d7

    ; The cursor must be out of the way if the source is the screen.
    move.l [QuickDrawGlobals::SCREEN,a4],d6
    cmp.l d6,d7
    bne CheckPort
    move.l [CopyBitsCall::FROM,a6],-[a7]
    move.l [BitMap::BOUNDS,a2],-[a7]
    jsr [ShieldCursorTrap,pc]

    ; Is the destination the port's image?
    CheckPort:
    movea.l [CopyBitsCall::TO_BITS,a6],a1
    move.l a3,d0
    beq OtherImage
    btst #0,d0
    bne OtherImage
    move.l [DrawingPort::BITS,a3],d0
    cmp.l [a1],d0
    bne OtherImage
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],d0
    cmp.l [BitMap::BOUNDS,a1],d0
    beq ToPort

    ; It isn't: the port's regions don't count.
    OtherImage:
    move.l a2,-[a7]
    move.l a1,-[a7]
    move.l [CopyBitsCall::FROM,a6],-[a7]
    move.l [CopyBitsCall::TO,a6],-[a7]
    move.w [CopyBitsCall::MODE,a6],-[a7]
    move.l [QuickDrawGlobals::WIDE_REGION,a4],-[a7]
    move.l [a7],-[a7]
    move.l [CopyBitsCall::REGION,a6],-[a7]
    bne StretchImage
    move.l [QuickDrawGlobals::WIDE_REGION,a4],[a7]
    StretchImage:
    jsr [StretchBits,pc]
    bra Copied
    ToPort:
    move.l a2,-[a7]
    move.l [CopyBitsCall::FROM,a6],-[a7]
    move.l [CopyBitsCall::TO,a6],-[a7]
    move.w [CopyBitsCall::MODE,a6],-[a7]
    move.l [CopyBitsCall::REGION,a6],-[a7]
    move.l [DrawingPort::ROUTINES,a3],d0
    movea.l [StdBitsVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::IMAGE,a0],a0
    Call:
    jsr [a0]
    Copied:
    cmp.l d6,d7
    bne Done
    jsr [ShowCursorTrap,pc]
    Done:
    movem.l [a7]+,d6-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0016,a7
    jmp [a0]
.endproc

;; Copies the points of an image where another image, the mask, is black: the CopyMask trap. The sizes must be the same.
;; If the destination is the port's image, its regions count.
;; In: 4(a7) = the destination's rectangle, 8(a7) = the mask's, 12(a7) = the source's, 16(a7) = the destination's
;; <BitMap>, 20(a7) = the mask's, 24(a7) = the source's, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the six
;; Keeps: d0-d7, a1-a6
.proc CopyMask
    link a6,#CopyMaskFrame::LOCALS
    movem.l d0-d7/a1-a4,-[a7]
    move.l a7,[CopyMaskFrame::STACK,a6]
    movea.l [a5],a2
    move.l [QuickDrawGlobals::WIDE_REGION,a2],[CopyMaskFrame::CLIP,a6]
    move.l [QuickDrawGlobals::WIDE_REGION,a2],[CopyMaskFrame::VISIBLE,a6]
    movea.l [a2],a2
    movea.l [CopyMaskFrame::TO_BITS,a6],a4
    movea.l [CopyMaskFrame::TO,a6],a3
    move.l [DrawingPort::BITS,a2],d0
    cmp.l [a4],d0
    bne Clip
    move.l [DrawingPort::CLIP,a2],[CopyMaskFrame::CLIP,a6]
    move.l [DrawingPort::VISIBLE,a2],[CopyMaskFrame::VISIBLE,a6]
    Clip:
    move.l a3,-[a7]
    pea [BitMap::BOUNDS,a4]
    movea.l [CopyMaskFrame::CLIP,a6],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [CopyMaskFrame::VISIBLE,a6],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    move.w #4,-[a7]
    pea [CopyMaskFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    jsr [HideCursorTrap,pc]

    ; The masks of the two regions, each at a word of the destination. One that is a rectangle gets its mask here, for
    ; all lines.
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d1
    andi.w #$FFF0,d1
    add.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d1
    move.w d1,[CopyMaskFrame::ORIGIN,a6]
    movea.l [CopyMaskFrame::CLIP,a6],a0
    lea [CopyMaskFrame::CLIP_MASK,a6],a1
    NextRegion:
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    seq d7
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [CopyMaskFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [CopyMaskFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    tst.b d7
    beq RegionDone
    move.w #FIRST_LINE,[RegionMask::LINE,a1]
    move.w #REGION_END,[RegionMask::NEXT_LINE,a1]
    movea.l [RegionMask::MASK,a1],a0
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d3
    sub.w [CopyMaskFrame::ORIGIN,a6],d3
    move.w [CopyMaskFrame::SEEN + Rectangle::RIGHT,a6],d4
    sub.w [CopyMaskFrame::ORIGIN,a6],d4
    jsr [InvertColumns,pc]
    RegionDone:
    lea [CopyMaskFrame::VISIBLE_MASK,a6],a0
    cmpa.l a0,a1
    beq FindAddresses
    movea.l a0,a1
    movea.l [CopyMaskFrame::VISIBLE,a6],a0
    bra NextRegion

    ; The first line of all three. D6 is how far to shift the source to the right, and D7 how far to shift the mask.
    FindAddresses:
    move.w [BitMap::ROW_BYTES,a4],d1
    ext.l d1
    move.l d1,[CopyMaskFrame::TO_ROW_BYTES,a6]
    move.w [CopyMaskFrame::SEEN,a6],d0
    sub.w [BitMap::BOUNDS,a4],d0
    mulu d1,d0
    movea.l [a4],a0
    adda.l d0,a0
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d0
    lsr.w #4,d0
    add.w d0,d0
    adda.w d0,a0
    move.l a0,[CopyMaskFrame::TO_ADDRESS,a6]
    movea.l [CopyMaskFrame::FROM,a6],a1
    movea.l [CopyMaskFrame::FROM_BITS,a6],a2
    move.w [BitMap::ROW_BYTES,a2],d1
    ext.l d1
    move.l d1,[CopyMaskFrame::FROM_ROW_BYTES,a6]
    move.w [Rectangle::LEFT,a3],d6
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d6
    move.w [Rectangle::LEFT,a1],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a2],d1
    sub.w d1,d6
    andi.w #$000F,d6
    move.w [CopyMaskFrame::SEEN,a6],d0
    sub.w [a3],d0
    add.w [a1],d0
    sub.w [BitMap::BOUNDS,a2],d0
    mulu [BitMap::ROW_BYTES,a2],d0
    movea.l [a2],a0
    adda.l d0,a0
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [Rectangle::LEFT,a3],d0
    add.w [Rectangle::LEFT,a1],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a2],d0
    add.w d6,d0
    lsr.w #4,d0
    add.w d0,d0
    adda.w d0,a0
    move.l a0,[CopyMaskFrame::FROM_ADDRESS,a6]
    movea.l [CopyMaskFrame::MASK_FROM,a6],a1
    movea.l [CopyMaskFrame::MASK_BITS,a6],a2
    move.w [BitMap::ROW_BYTES,a2],d1
    ext.l d1
    move.l d1,[CopyMaskFrame::MASK_ROW_BYTES,a6]
    move.w [Rectangle::LEFT,a3],d7
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a4],d7
    move.w [Rectangle::LEFT,a1],d1
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a2],d1
    sub.w d1,d7
    andi.w #$000F,d7
    move.w [CopyMaskFrame::SEEN,a6],d0
    sub.w [a3],d0
    add.w [a1],d0
    sub.w [BitMap::BOUNDS,a2],d0
    mulu [BitMap::ROW_BYTES,a2],d0
    movea.l [a2],a0
    adda.l d0,a0
    move.w [CopyMaskFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [Rectangle::LEFT,a3],d0
    add.w [Rectangle::LEFT,a1],d0
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a2],d0
    add.w d7,d0
    lsr.w #4,d0
    add.w d0,d0
    adda.w d0,a0
    move.l a0,[CopyMaskFrame::MASK_ADDRESS,a6]
    move.w [CopyMaskFrame::SEEN,a6],d5
    NextLine:
    move.w d5,d0
    lea [CopyMaskFrame::CLIP_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.w d5,d0
    lea [CopyMaskFrame::VISIBLE_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    movea.l [CopyMaskFrame::CLIP_MASK + RegionMask::MASK,a6],a0
    movea.l [CopyMaskFrame::VISIBLE_MASK + RegionMask::MASK,a6],a1
    movea.l [CopyMaskFrame::FROM_ADDRESS,a6],a2
    movea.l [CopyMaskFrame::MASK_ADDRESS,a6],a3
    movea.l [CopyMaskFrame::TO_ADDRESS,a6],a4
    move.w [CopyMaskFrame::CLIP_MASK + RegionMask::LONGS,a6],d3

    ; The source where the mask and both regions have a set bit, and the rest as it is.
    NextLong:
    move.l [-2,a2],d0
    lsr.l d6,d0
    swap d0
    move.l [a2]+,d1
    lsr.l d6,d1
    move.w d1,d0
    move.l [-2,a3],d1
    lsr.l d7,d1
    swap d1
    move.l [a3]+,d2
    lsr.l d7,d2
    move.w d2,d1
    and.l [a0]+,d1
    and.l [a1]+,d1
    and.l d1,d0
    not.l d1
    and.l [a4],d1
    or.l d1,d0
    move.l d0,[a4]+
    dbf d3,NextLong
    move.l [CopyMaskFrame::FROM_ROW_BYTES,a6],d0
    add.l d0,[CopyMaskFrame::FROM_ADDRESS,a6]
    move.l [CopyMaskFrame::MASK_ROW_BYTES,a6],d0
    add.l d0,[CopyMaskFrame::MASK_ADDRESS,a6]
    move.l [CopyMaskFrame::TO_ROW_BYTES,a6],d0
    add.l d0,[CopyMaskFrame::TO_ADDRESS,a6]
    addq.w #1,d5
    cmp.w [CopyMaskFrame::SEEN + Rectangle::BOTTOM,a6],d5
    bne NextLine
    jsr [ShowCursorTrap,pc]
    Done:
    movea.l [CopyMaskFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0018,a7
    jmp [a0]
.endproc

;; Finds what a filling reaches that starts at a point and that black points stop: the SeedFill trap. Those points are
;; black in the result, an image of the same size.
;; In: 4(a7) = the point, its line and its column, two words, 8(a7) = the words of a line, 10(a7) = how many lines, a
;;   word, 12(a7) = the bytes from a line of the result to the next, a word, 14(a7) = the same for the image, a word,
;;   16(a7) = where the result goes, 20(a7) = the image
;; Out: a7 = after the seven
;; Keeps: d3-d7, a2-a6
.proc SeedFill
    movea.l [a7]+,a0
    moveq #-1,d0 ; what is outside isn't reached, and in the end the result is inverted
    move.l d0,-[a7]
    bra CalcMask::Start
.endproc

;; Finds what a filling from all around an image doesn't reach, where black points stop it, for <CopyMask>: the CalcMask
;; trap. Those points are black in the result, an image of the same size.
;; In: 4(a7) = the words of a line, 6(a7) = how many lines, a word, 8(a7) = the bytes from a line of the result to the
;;   next, a word, 10(a7) = the same for the image, a word, 12(a7) = where the result goes, 16(a7) = the image
;; Out: a7 = after the six
;; Keeps: d3-d7, a2-a6
.proc CalcMask
    movea.l [a7]+,a0
    moveq #-1,d0 ; no point to start from
    move.l d0,-[a7]
    clr.l -[a7]
    Start:
    move.l a0,-[a7]
    link a6,#SeedFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    move.l a7,[SeedFrame::STACK,a6]
    move.w [SeedFrame::WORDS,a6],d5
    ble.w Done
    subq.w #1,d5
    subq.w #1,[SeedFrame::LINES,a6]
    blt.w Done
    move.w [SeedFrame::WORDS,a6],d0
    add.w d0,d0
    move.w [SeedFrame::TO_ROW_BYTES,a6],d1
    sub.w d0,d1
    move.w d1,[SeedFrame::TO_GAP,a6]

    ; In the result, a clear bit is a point that is reached: none at first but the one to start from.
    movea.l [SeedFrame::TO,a6],a2
    moveq #-1,d0
    move.w [SeedFrame::LINES,a6],d3
    NextBlackLine:
    move.w d5,d2
    NextBlackWord:
    move.w d0,[a2]+
    dbf d2,NextBlackWord
    adda.w d1,a2
    dbf d3,NextBlackLine
    move.w [SeedFrame::SEED,a6],d0
    blt MakeOutside
    mulu [SeedFrame::TO_ROW_BYTES,a6],d0
    movea.l [SeedFrame::TO,a6],a0
    adda.l d0,a0
    move.w [SeedFrame::SEED + Point::ACROSS,a6],d0
    move.w d0,d1
    lsr.w #3,d0
    not.w d1
    bclr d1,[0,a0,d0.w]

    ; A line on the stack is what is above the first line and below the last.
    MakeOutside:
    move.l [SeedFrame::OUTSIDE,a6],d6
    move.w d5,d1
    NextOutsideWord:
    move.w d6,-[a7]
    dbf d1,NextOutsideWord
    movea.l [SeedFrame::FROM,a6],a0
    movea.l [SeedFrame::TO,a6],a2

    ; Goes through all lines, down and up in turns, until nothing changes. D7 says if anything did.
    Sweep:
    sf d7
    move.w [SeedFrame::LINES,a6],d4
    movea.l a7,a1
    NextLine:
    move.l d6,d1
    move.w d5,d3

    ; To the right: a point is reached if the one in the line before or the one to its left is, unless the image is
    ; black. D1's high word has the word to the left. A0 is the image, A1 the line before, and A2 the line.
    NextRight:
    move.w [a2],d1
    bne FillRight
    addq.w #2,a0
    addq.w #2,a1
    addq.w #2,a2
    swap d1
    dbf d3,NextRight
    bra.w Leftward
    FillRight:
    move.w [a0]+,d2
    and.w [a1]+,d1
    or.w d2,d1
    bra CheckRight
    SpreadRight:
    move.w d0,d1
    CheckRight:
    move.l d1,d0
    lsr.l #1,d0
    and.w d1,d0
    or.w d2,d0
    cmp.w d1,d0
    bne SpreadRight
    cmp.w [a2],d1
    beq SameRight
    st d7
    SameRight:
    move.w d1,[a2]+
    swap d1
    dbf d3,NextRight

    ; Then to the left in the same line.
    Leftward:
    move.l d6,d1
    move.w d5,d3
    NextLeft:
    move.w -[a2],d1
    bne FillLeft
    subq.w #2,a0
    subq.w #2,a1
    swap d1
    dbf d3,NextLeft
    bra LineDone
    FillLeft:
    move.w -[a0],d2
    and.w -[a1],d1
    or.w d2,d1
    bra CheckLeft
    SpreadLeft:
    move.w d0,d1
    CheckLeft:
    move.l d1,d0
    rol.l #1,d0
    and.w d1,d0
    or.w d2,d0
    cmp.w d1,d0
    bne SpreadLeft
    cmp.w [a2],d1
    beq SameLeft
    st d7
    move.w d1,[a2]
    SameLeft:
    swap d1
    dbf d3,NextLeft
    LineDone:
    adda.w [SeedFrame::FROM_ROW_BYTES,a6],a0
    adda.w [SeedFrame::TO_ROW_BYTES,a6],a2
    movea.l a2,a1
    suba.w [SeedFrame::TO_ROW_BYTES,a6],a1
    dbf d4,NextLine

    ; The next time the other way.
    neg.w [SeedFrame::FROM_ROW_BYTES,a6]
    neg.w [SeedFrame::TO_ROW_BYTES,a6]
    adda.w [SeedFrame::FROM_ROW_BYTES,a6],a0
    adda.w [SeedFrame::TO_ROW_BYTES,a6],a2
    tst.b d7
    bne.w Sweep

    ; <SeedFill> wants what is reached.
    tst.w d6
    bpl Done
    move.w [SeedFrame::TO_GAP,a6],d1
    movea.l [SeedFrame::TO,a6],a2
    move.w [SeedFrame::LINES,a6],d3
    NextInvertedLine:
    move.w d5,d2
    NextInvertedWord:
    not.w [a2]+
    dbf d2,NextInvertedWord
    adda.w d1,a2
    dbf d3,NextInvertedLine
    Done:
    movea.l [SeedFrame::STACK,a6],a7
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0018,a7
    jmp [a0]
.endproc

;; Moves what is in a rectangle of the current port, and fills what that leaves empty with the background's pattern: the
;; ScrollRect trap. With a hidden pen, or no distance, it only makes the region empty.
;; In: 4(a7) = a handle to the region for what is left empty, 8(a7) = how far down, a word, 10(a7) = how far across, a
;;   word, 12(a7) = the rectangle, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc ScrollRect
    link a6,#ScrollFrame::LOCALS
    movem.l d6-d7/a3-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt.w Nothing
    tst.l [ScrollFrame::DISTANCES,a6]
    beq.w Nothing
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l [a7]+,d7
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l [a7]+,d6

    ; D7 is the part of the rectangle that can be seen, and D6 where that goes.
    move.l d7,-[a7]
    move.l [ScrollFrame::RECTANGLE,a6],-[a7]
    jsr [RectRgn,pc]
    move.l d7,-[a7]
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    move.l d7,-[a7]
    jsr [SectRgn,pc]
    move.l d7,-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l d7,-[a7]
    jsr [SectRgn,pc]
    move.l d7,-[a7]
    move.l d6,-[a7]
    jsr [CopyRgn,pc]
    move.l d6,-[a7]
    move.l [ScrollFrame::DISTANCES,a6],-[a7]
    jsr [OfsetRgn,pc]

    ; The source's rectangle is the destination's, moved back.
    movea.l [ScrollFrame::RECTANGLE,a6],a0
    move.l [a0]+,[ScrollFrame::FROM,a6]
    move.l [a0]+,[ScrollFrame::FROM + Rectangle::BOTTOM,a6]
    move.l [ScrollFrame::DISTANCES,a6],d0
    sub.w d0,[ScrollFrame::FROM + Rectangle::LEFT,a6]
    sub.w d0,[ScrollFrame::FROM + Rectangle::RIGHT,a6]
    swap d0
    sub.w d0,[ScrollFrame::FROM,a6]
    sub.w d0,[ScrollFrame::FROM + Rectangle::BOTTOM,a6]

    ; What is left empty is where nothing goes.
    move.l d7,-[a7]
    move.l d6,-[a7]
    move.l [ScrollFrame::UPDATE,a6],-[a7]
    jsr [DiffRgn,pc]
    move.l [ScrollFrame::RECTANGLE,a6],-[a7]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    jsr [ShieldCursorTrap,pc]
    pea [DrawingPort::BITS,a3]
    move.l [a7],-[a7]
    pea [ScrollFrame::FROM,a6]
    move.l [ScrollFrame::RECTANGLE,a6],-[a7]
    clr.w -[a7] ; <Mode::COPY>
    clr.l -[a7] ; no pattern
    move.l d6,-[a7]
    move.l d7,-[a7]
    move.l [QuickDrawGlobals::WIDE_REGION,a4],-[a7]
    jsr [DrawImage,pc]
    pea [DrawingPort::BITS,a3]
    move.l [a7],-[a7]
    move.l [ScrollFrame::RECTANGLE,a6],-[a7]
    move.l [a7],-[a7]
    move.w #Mode::PATTERN | Mode::COPY,-[a7]
    pea [DrawingPort::BACK_PATTERN,a3]
    move.l [ScrollFrame::UPDATE,a6],-[a7]
    move.l [QuickDrawGlobals::WIDE_REGION,a4],-[a7]
    move.l [a7],-[a7]
    jsr [DrawImage,pc]
    jsr [ShowCursorTrap,pc]
    movea.l d7,a0
    Trap DisposHandle
    movea.l d6,a0
    Trap DisposHandle
    bra Done
    Nothing:
    move.l [ScrollFrame::UPDATE,a6],-[a7]
    jsr [SetEmptyRgn,pc]
    Done:
    movem.l [a7]+,d6-d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Packs bytes: the PackBits trap. The packed data has runs, each a byte and what it is for: 0 to 127 for as many bytes
;; and one more, which follow, and -1 to -127 for one byte, which comes as often as the number without the sign, and
;; once more.
;; In: 4(a7) = how many bytes, up to 127, a word, 6(a7) = where the address to write to is, 10(a7) = where the address
;;   of the bytes is
;; Out: a7 = after the three; the two addresses are those after the data
;; Keeps: d3-d7, a2-a6
.proc PackBits
    move.l a2,-[a7]
    movea.l [4 + PackCall::FROM,a7],a0
    movea.l [a0],a0
    movea.l [4 + PackCall::TO,a7],a1
    movea.l [a1],a1
    move.w [4 + PackCall::COUNT,a7],d1
    subq.w #1,d1
    blt SetAddresses

    ; D1 counts the bytes, D0 is the last one, A2 the run's byte, and D2 the address after the run's first byte, a word.
    move.b [a0]+,d0
    bra StartRun
    EndSame:
    move.b [-1,a0],d0
    sub.w a0,d2
    addq.w #1,d2
    move.b d2,[a2]
    StartRun:
    move.w a0,d2
    movea.l a1,a2
    clr.b [a1]+
    cmp.b [a0],d0 ; three that are the same start a run of one byte
    bne AddDifferent
    cmp.b [1,a0],d0
    bne AddDifferent
    bra StartSame
    NextDifferent:
    move.b [a0]+,d0
    cmp.b [a0],d0
    bne AddDifferent
    cmp.b [1,a0],d0
    beq CheckEnd
    AddDifferent:
    move.b d0,[a1]+
    dbf d1,NextDifferent
    sub.w a0,d2
    neg.w d2
    move.b d2,[a2]
    bra SetAddresses
    CheckEnd:
    tst.w d1 ; the two after the last byte don't count
    beq AddDifferent

    ; Three are the same: ends the run before them.
    sub.w a0,d2
    not.w d2
    move.b d2,[a2]
    move.l a0,d2
    movea.l a1,a2
    clr.b [a1]+
    StartSame:
    move.b d0,[a1]+
    NextSame:
    cmp.b [a0]+,d0
    dbne d1,NextSame
    beq EndLastSame
    subq.w #1,d1
    bge EndSame
    EndLastSame:
    sub.w a0,d2
    addq.w #1,d2
    move.b d2,[a2]
    SetAddresses:
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.w [4 + PackCall::COUNT,a7],d0
    movea.l [4 + PackCall::FROM,a7],a0
    add.l d0,[a0]
    movea.l [4 + PackCall::TO,a7],a2
    move.l a1,[a2]
    movea.l [a7]+,a2
    Return:
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Gets the bytes back that <PackBits> packed: the UnpackBits trap.
;; In: 4(a7) = how many bytes to get, a word, 6(a7) = where the address to write to is, 10(a7) = where the address of
;;   the packed data is
;; Out: a7 = after the three; the two addresses are those after the data
;; Keeps: d3-d7, a2-a6
.proc UnpackBits
    movea.l [PackCall::FROM,a7],a0
    movea.l [a0],a0
    movea.l [PackCall::TO,a7],a1
    movea.l [a1],a1
    move.w [PackCall::COUNT,a7],d2
    ext.l d2
    add.l a1,d2
    bra NextRun
    Different:
    ext.w d1
    NextDifferent:
    move.b [a0]+,[a1]+
    dbf d1,NextDifferent
    NextRun:
    cmpa.l d2,a1
    bcc Done
    move.b [a0]+,d1
    bpl Different
    neg.b d1
    bvs NextRun ; -128 is nothing
    ext.w d1
    move.b [a0]+,d0
    NextSame:
    move.b d0,[a1]+
    dbf d1,NextSame
    bra NextRun
    Done:
    move.l a0,d0
    movea.l [PackCall::FROM,a7],a0
    move.l d0,[a0]
    movea.l [PackCall::TO,a7],a0
    move.l a1,[a0]
    bra PackBits::Return
.endproc
