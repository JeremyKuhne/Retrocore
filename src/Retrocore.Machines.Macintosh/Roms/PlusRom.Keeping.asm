; retrocore: style=strict
;; Macintosh Plus and SE ROMs: keeping QuickDraw's calls in a picture ($40E278-$40E511 and $418A04-$418C9D)
;;
;; What the drawing routines call to put themselves in the picture that is kept. What a call needs of the port goes in
;; the picture before it, if it isn't what the picture had last.

;; Gets the next bytes of the picture that is drawn, with the port's own routine or <StdGetPic>.
;; In: 4(a7) = how many bytes, a word, 6(a7) = where they go, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc GetPictureData
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdGetPicVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::GET_PICTURE,a0],a0
    Call:
    jmp [a0]
.endproc

;; Puts bytes in the picture that is kept, with the port's own routine or <StdPutPic>.
;; In: 4(a7) = how many bytes, a word, 6(a7) = where they are, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc KeepData
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdPutPicVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::PUT_PICTURE,a0],a0
    Call:
    jmp [a0]
.endproc

;; Puts a byte in the picture that is kept.
;; In: d0 = the byte, a5 = where the address of <QuickDrawGlobals> is
;; Keeps: d3-d7, a2-a6
.proc KeepByte
    movea.l [a7]+,a0
    move.b d0,-[a7]

    ; Falls into <KeepStackByte>.
    move.l a0,-[a7]
.endproc

;; Puts a byte in the picture that is kept.
;; In: 4(a7) = the byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepStackByte
    pea [4,a7]
    move.w #1,-[a7]
    jsr [KeepData,pc]
    movea.l [a7]+,a0
    tst.b [a7]+
    jmp [a0]
.endproc

;; Puts a word in the picture that is kept.
;; In: 4(a7) = the word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepWord
    pea [4,a7]
    move.w #2,-[a7]
    jsr [KeepData,pc]
    movea.l [a7]+,a0
    tst.w [a7]+
    jmp [a0]
.endproc

;; Puts a long in the picture that is kept.
;; In: 4(a7) = the long, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepLong
    pea [4,a7]
    move.w #4,-[a7]
    jsr [KeepData,pc]
    move.l [a7]+,[a7]
    rts
.endproc

;; Puts a pattern in the picture that is kept.
;; In: 4(a7) = the pattern's address, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepPattern
    movea.l [a7]+,a0
    move.w #8,-[a7]
    move.l a0,-[a7]
    jmp [KeepData,pc]
.endproc

;; Puts a shape's code in the picture that is kept, and its rectangle, if that isn't the last shape's.
;; In: 4(a7) = the rectangle, 8(a7) = the code, a shape's <PictureCode> plus the <Verb>, a byte, a5 = where the address
;;   of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc KeepShape
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.b [a7]+,d0
    move.l a0,-[a7]
    move.l [a1],d2
    move.l [Rectangle::BOTTOM,a1],d1
    movea.l [a5],a0
    movea.l [a0],a0
    movea.l [DrawingPort::PICTURE,a0],a0
    movea.l [a0],a0
    cmp.l [PictureSave::RECTANGLE,a0],d2
    bne OtherRectangle
    cmp.l [PictureSave::RECTANGLE + 4,a0],d1
    bne OtherRectangle
    addq.w #PictureCode::SAME,d0
    jmp [KeepByte,pc]
    OtherRectangle:
    move.l d2,[PictureSave::RECTANGLE,a0]
    move.l d1,[PictureSave::RECTANGLE + 4,a0]
    move.l a1,-[a7]
    move.w #8,-[a7]
    jsr [KeepByte,pc]
    jsr [KeepData,pc]
    rts
.endproc

;; Puts a block that starts with its size, a polygon or a region, in the picture that is kept.
;; In: 4(a7) = a handle to the block, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepBlock
    movea.l [4,a7],a0
    Trap HLock
    movea.l [4,a7],a0
    movea.l [a0],a0
    move.l a0,-[a7]
    move.w [a0],-[a7]
    jsr [KeepData,pc]
    movea.l [4,a7],a0
    Trap HUnlock
    move.l [a7]+,[a7]
    rts
.endproc

;; Puts what a shape's drawing needs of the port in the picture that is kept, where it isn't what the picture had last:
;; to frame, the pen's size, its mode and its pattern, to paint, only the last two, to erase, the background's pattern,
;; and to fill, the pattern to fill with. There must be a picture.
;; In: 4(a7) = the <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KeepVerb
    link a6,#0
    movem.l d5-d7/a3-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.b [8,a6],d7
    cmpi.b #Verb::PAINT,d7
    blt Frame
    beq.w Paint
    cmpi.b #Verb::INVERT,d7
    beq.w Done
    blt Erase
    move.l [DrawingPort::FILL_PATTERN,a3],d5
    move.l [DrawingPort::FILL_PATTERN + 4,a3],d6
    cmp.l [PictureSave::FILL_PATTERN,a4],d5
    bne OtherFillPattern
    cmp.l [PictureSave::FILL_PATTERN + 4,a4],d6
    beq.w Done
    OtherFillPattern:
    move.l d5,[PictureSave::FILL_PATTERN,a4]
    move.l d6,[PictureSave::FILL_PATTERN + 4,a4]
    moveq #PictureCode::FILL_PATTERN,d0
    jsr [KeepByte,pc]
    pea [DrawingPort::FILL_PATTERN,a3]
    jsr [KeepPattern,pc]
    bra.w Done
    Erase:
    move.l [DrawingPort::BACK_PATTERN,a3],d5
    move.l [DrawingPort::BACK_PATTERN + 4,a3],d6
    cmp.l [PictureSave::BACK_PATTERN,a4],d5
    bne OtherBackPattern
    cmp.l [PictureSave::BACK_PATTERN + 4,a4],d6
    beq.w Done
    OtherBackPattern:
    move.l d5,[PictureSave::BACK_PATTERN,a4]
    move.l d6,[PictureSave::BACK_PATTERN + 4,a4]
    moveq #PictureCode::BACK_PATTERN,d0
    jsr [KeepByte,pc]
    pea [DrawingPort::BACK_PATTERN,a3]
    jsr [KeepPattern,pc]
    bra Done
    Frame:
    move.l [DrawingPort::PEN_SIZE,a3],d6
    cmp.l [PictureSave::PEN_SIZE,a4],d6
    beq Paint
    moveq #PictureCode::PEN_SIZE,d0
    jsr [KeepByte,pc]
    move.l d6,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d6,[PictureSave::PEN_SIZE,a4]
    Paint:
    move.w [DrawingPort::PEN_MODE,a3],d6
    cmp.w [PictureSave::PEN_MODE,a4],d6
    beq HasMode
    moveq #PictureCode::PEN_MODE,d0
    jsr [KeepByte,pc]
    move.w d6,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d6,[PictureSave::PEN_MODE,a4]
    HasMode:
    move.l [DrawingPort::PEN_PATTERN,a3],d5
    move.l [DrawingPort::PEN_PATTERN + 4,a3],d6
    cmp.l [PictureSave::PEN_PATTERN,a4],d5
    bne OtherPenPattern
    cmp.l [PictureSave::PEN_PATTERN + 4,a4],d6
    beq Done
    OtherPenPattern:
    move.l d5,[PictureSave::PEN_PATTERN,a4]
    move.l d6,[PictureSave::PEN_PATTERN + 4,a4]
    moveq #PictureCode::PEN_PATTERN,d0
    jsr [KeepByte,pc]
    pea [DrawingPort::PEN_PATTERN,a3]
    jsr [KeepPattern,pc]
    Done:
    movem.l [a7]+,d5-d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Finds if a picture is kept, and puts the port's colors, its origin and its clipping region in it, where they aren't
;; what the picture had last. If the pen is hidden, apart from what <OpenPicture> does, the drawing isn't kept.
;; In: a5 = where the address of <QuickDrawGlobals> is
;; Out: d0 = 1 if the drawing must go in the picture, and else what it was, zero = set if there is no picture,
;;   negative = set if the pen is hidden apart from that, a3 = the current port, a4 = the address of <QuickDrawGlobals>
;; Keeps: d3-d7, a2, a5-a7
.proc KeepPort
    move.l d7,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    tst.l [DrawingPort::PICTURE,a3]
    beq.w Done
    cmpi.w #$FFFF,[DrawingPort::PEN_VISIBLE,a3]
    blt.w Done
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l [DrawingPort::FORE_COLOR,a3],d7
    cmp.l [PictureSave::FORE_COLOR,a4],d7
    beq HasForeColor
    moveq #PictureCode::FORE_COLOR,d0
    jsr [KeepByte,pc]
    move.l d7,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureSave::FORE_COLOR,a4]
    HasForeColor:
    move.l [DrawingPort::BACK_COLOR,a3],d7
    cmp.l [PictureSave::BACK_COLOR,a4],d7
    beq HasBackColor
    moveq #PictureCode::BACK_COLOR,d0
    jsr [KeepByte,pc]
    move.l d7,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureSave::BACK_COLOR,a4]
    HasBackColor:
    move.l [DrawingPort::RECTANGLE,a3],d0
    cmp.l [PictureSave::ORIGIN,a4],d0
    beq HasOrigin
    move.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a3],d7 ; how far it moves
    sub.w [PictureSave::ORIGIN + Point::ACROSS,a4],d7
    add.w d7,[PictureSave::ORIGIN + Point::ACROSS,a4]
    swap d7
    move.w [DrawingPort::RECTANGLE,a3],d7
    sub.w [PictureSave::ORIGIN,a4],d7
    add.w d7,[PictureSave::ORIGIN,a4]
    moveq #PictureCode::ORIGIN,d0
    jsr [KeepByte,pc]
    move.l d7,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    HasOrigin:
    clr.b -[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l [PictureSave::CLIP,a4],-[a7]
    jsr [EqualRgn,pc]
    tst.b [a7]+
    bne HasClip
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l [PictureSave::CLIP,a4],-[a7]
    moveq #PictureCode::CLIP,d0
    jsr [KeepByte,pc]
    move.l [DrawingPort::CLIP,a3],-[a7]
    jsr [KeepBlock,pc]
    jsr [CopyRgn,pc]
    HasClip:
    movea.l [a5],a4
    moveq #1,d0
    Done:
    movem.l [a7]+,d7
    rts
.endproc
