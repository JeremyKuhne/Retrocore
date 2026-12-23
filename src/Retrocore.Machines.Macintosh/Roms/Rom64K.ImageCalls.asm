; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's calls for images, scrolling and packed data ($409A1E-$409E2B)
;;
;; A call to copy an image goes to the port's own routine, or to <StdBits>, if the image is copied to the port's.
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls.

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

;; The parameters of <PackBits> and <UnpackBits>, from A6.
.enum PackCall
    ;; How many bytes there are to pack, or to get: a word.
    COUNT = 8
    ;; Where the address that they go to is.
    TO = 10
    ;; Where the address that they come from is.
    FROM = 14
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
    move.b #PictureCode::IMAGE,[a7] ; a mistake: with a region the code is one more
    HasRegionCode:
    cmpi.w #LEAST_PACKED_BYTES,d5
    blt KeepCode
    addq.b #PictureCode::PACKED_IMAGE - PictureCode::IMAGE,[a7]
    KeepCode:
    jsr [KeepStackByte,pc]
    pea [StdBitsFrame::KEPT_BITS + BitMap::ROW_BYTES,a6]
    move.w #BIT_MAP_BYTES - BitMap::ROW_BYTES,-[a7]
    jsr [KeepData,pc]
    move.l [StdBitsFrame::FROM,a6],-[a7]
    move.w #8,-[a7]
    jsr [KeepData,pc]
    move.l [StdBitsFrame::TO,a6],-[a7]
    move.w #8,-[a7]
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
    cmpi.w #LEAST_PACKED_BYTES,d5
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
    lea [StdBits,pc],a0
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
    move.l d7,-[a7]
    jsr [DisposRgn,pc]
    move.l d6,-[a7]
    jsr [DisposRgn,pc]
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
    link a6,#0
    move.l a2,-[a7]
    movea.l [PackCall::FROM,a6],a0
    movea.l [a0],a0
    movea.l [PackCall::TO,a6],a1
    movea.l [a1],a1
    move.w [PackCall::COUNT,a6],d1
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
    clr.l d0
    move.w [PackCall::COUNT,a6],d0
    movea.l [PackCall::FROM,a6],a0
    add.l d0,[a0]
    movea.l [PackCall::TO,a6],a2
    move.l a1,[a2]
    movea.l [a7]+,a2
    unlk a6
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
    link a6,#0
    movea.l [PackCall::FROM,a6],a0
    movea.l [a0],a0
    movea.l [PackCall::TO,a6],a1
    movea.l [a1],a1
    move.w [PackCall::COUNT,a6],d2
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
    bcc.w Done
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
    movea.l [PackCall::FROM,a6],a0
    move.l d0,[a0]
    movea.l [PackCall::TO,a6],a0
    move.l a1,[a0]
    unlk a6
    movea.l [a7]+,a0
    adda.w #2 * 4 + 2,a7
    jmp [a0]
.endproc
