; retrocore: style=strict
;; Macintosh Plus and SE ROMs: doing a picture's calls again ($40DC18-$40E277 and $418394-$418A03)
;;
;; <DrawPicture> has <PlayCall> do one call after another. Each goes to the port's own routine or to QuickDraw's, with
;; its points mapped from the picture's rectangle to the one that it is drawn in.

;; The frame and the parameters of <PlayCall>, from A6.
.enum PlayFrame
    ;; A handle to the data of a polygon, a region, an image or a comment.
    BLOCK = -4
    ;; A handle to the region of what to draw of an image.
    MASK = -8
    ;; The rectangle to draw in, as it is mapped.
    TO = -16
    ;; The part of an image to draw.
    FROM = -24
    ;; An image's <BitMap>.
    BITS = -38
    ;; Not 0 if the code has <PictureCode::SAME>: a byte. A code for text has that bit too, and one for packed lines.
    HAS_SAME = -40
    ;; Where a line ends, a point.
    LINE_END = -44
    ;; A text, or a packed line.
    BUFFER = -300
    ;; Where the next packed byte is.
    PACKED = -304
    ;; Where the next byte of the image goes.
    UNPACKED = -308
    ;; Where the registers are.
    STACK = -312
    LOCALS = -312
    ;; The <PictureWalk>.
    WALK = 8
    ;; The result, a byte: 0 after the last call.
    RESULT = 12
.endenum

;; Does the next call of the picture that is drawn.
;; In: 4(a7) = the <PictureWalk>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the walk's address, (a7) = 0 after the last call, or without memory for one, or else 1, a byte that
;;   the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc PlayCall
    link a6,#PlayFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    move.l a7,[PlayFrame::STACK,a6]
    movea.l [a5],a4
    movea.l [a4],a3
    bsr.w ReadByte
    move.w d0,d7
    cmpi.b #PictureCode::END,d7
    bne HasCall
    clr.b [PlayFrame::RESULT,a6]
    bra.w Done
    HasCall:
    move.b #1,[PlayFrame::RESULT,a6]
    cmpi.w #PictureCode::LINE,d7
    bcs SetSomething

    ; A drawing: the higher four bits say what, and the lower three are a shape's <Verb>.
    move.b d7,d0
    andi.w #$00F0,d0
    btst #3,d7 ; <PictureCode::SAME>
    sne [PlayFrame::HAS_SAME,a6]
    andi.w #7,d7
    lsr.w #3,d0
    move.w [DrawingWays,pc,d0.w],d0
    jmp [DrawingWays,pc,d0.w]

    ;; Where the drawings go, by the higher four bits of their codes. The first two aren't drawings.
    DrawingWays:
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, PlayLine
    WayFrom DrawingWays, PlayRectangle
    WayFrom DrawingWays, PlayRoundRectangle
    WayFrom DrawingWays, PlayOval
    WayFrom DrawingWays, PlayArc
    WayFrom DrawingWays, PlayPolygon
    WayFrom DrawingWays, PlayRegion
    WayFrom DrawingWays, PlayImage
    WayFrom DrawingWays, PlayComment
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done
    WayFrom DrawingWays, Done

    ; The codes below set something for the ones after them.
    SetSomething:
    andi.w #$001F,d7
    add.w d7,d7
    move.w [SettingWays,pc,d7.w],d0
    jmp [SettingWays,pc,d0.w]

    ;; Where the settings go, by their codes.
    SettingWays:
    WayFrom SettingWays, Done
    WayFrom SettingWays, SetClip
    WayFrom SettingWays, SetBackPattern
    WayFrom SettingWays, SetFont
    WayFrom SettingWays, SetStyle
    WayFrom SettingWays, SetTextMode
    WayFrom SettingWays, SetSpaceExtra
    WayFrom SettingWays, SetPenSize
    WayFrom SettingWays, SetPenMode
    WayFrom SettingWays, SetPenPattern
    WayFrom SettingWays, SetFillPattern
    WayFrom SettingWays, SetOvalSize
    WayFrom SettingWays, SetOrigin
    WayFrom SettingWays, SetTextSize
    WayFrom SettingWays, SetForeColor
    WayFrom SettingWays, SetBackColor
    WayFrom SettingWays, SetTextScale
    WayFrom SettingWays, SkipVersion
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done
    WayFrom SettingWays, Done

    ; The region goes in the walk as it is, and mapped, with the port's own region, in the port.
    SetClip:
    bsr.w ReadBlock
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PlayFrame::BLOCK,a6],-[a7]
    move.l [PictureWalk::CLIP,a2],-[a7]
    CopyClip:
    jsr [CopyRgn,pc]
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PlayFrame::BLOCK,a6],-[a7]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapRgn,pc]
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PlayFrame::BLOCK,a6],-[a7]
    move.l [PictureWalk::PORT_CLIP,a2],-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    jsr [SectRgn,pc]
    bra.w FreeBlock
    ReadEight:
    moveq #8,d6
    bra.w ReadSetting
    ReadFour:
    moveq #4,d6
    bra.w ReadSetting
    ReadTwo:
    moveq #2,d6
    bra.w ReadSetting
    SetForeColor:
    lea [DrawingPort::FORE_COLOR,a3],a3
    bra ReadFour
    SetBackColor:
    lea [DrawingPort::BACK_COLOR,a3],a3
    bra ReadFour
    SetBackPattern:
    lea [DrawingPort::BACK_PATTERN,a3],a3
    bra ReadEight
    SetFont:
    lea [DrawingPort::FONT,a3],a3
    bra ReadTwo
    SetStyle:
    lea [DrawingPort::STYLE,a3],a3
    moveq #1,d6
    bra.w ReadSetting
    SetTextMode:
    lea [DrawingPort::TEXT_MODE,a3],a3
    bra ReadTwo
    SetTextSize:
    lea [DrawingPort::TEXT_SIZE,a3],a3
    bra ReadTwo
    SetSpaceExtra:
    lea [DrawingPort::SPACE_EXTRA,a3],a3
    bra ReadFour
    SetPenSize:
    jsr [ReadLong,pc]
    move.l d0,[DrawingPort::PEN_SIZE,a3]
    pea [DrawingPort::PEN_SIZE,a3]
    movea.l [PlayFrame::WALK,a6],a2
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [ScalePt,pc]
    bra.w Done

    ; What text is enlarged by is scaled to the rectangle, too.
    SetTextScale:
    movea.l [PlayFrame::WALK,a6],a3
    jsr [ReadLong,pc]
    move.l d0,[PictureWalk::NUMERATORS,a3]
    jsr [ReadLong,pc]
    move.l d0,[PictureWalk::DENOMINATORS,a3]

    ; The Macintosh SE's ROM first makes the denominators the size of the picture, so that they stay exact.
    .if SE_ROM
    pea [PictureWalk::NUMERATORS,a3]
    pea [PictureWalk::DENOMINATORS,a3]
    pea [PictureWalk::FROM,a3]
    jsr [ScaleRatio,pc]
    .endif
    pea [PictureWalk::NUMERATORS,a3]
    pea [PictureWalk::FROM,a3]
    pea [PictureWalk::TO,a3]
    jsr [ScalePt,pc]
    bra.w Done
    SkipVersion:
    bsr.w ReadByte
    bra.w Done
    SetPenMode:
    lea [DrawingPort::PEN_MODE,a3],a3
    bra.w ReadTwo
    SetPenPattern:
    lea [DrawingPort::PEN_PATTERN,a3],a3
    bra.w ReadEight
    SetFillPattern:
    lea [DrawingPort::FILL_PATTERN,a3],a3
    bra.w ReadEight
    SetOvalSize:
    jsr [ReadLong,pc]
    movea.l [PlayFrame::WALK,a6],a2
    move.l d0,[PictureWalk::OVAL_SIZE,a2]
    pea [PictureWalk::OVAL_SIZE,a2]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [ScalePt,pc]
    bra.w Done

    ; The picture's rectangle and the patterns' place move with the port's origin.
    SetOrigin:
    jsr [ReadLong,pc]
    movea.l [PlayFrame::WALK,a6],a2
    add.w d0,[PictureWalk::FROM,a2]
    add.w d0,[PictureWalk::FROM + Rectangle::BOTTOM,a2]
    add.w d0,[QuickDrawGlobals::PATTERN_ORIGIN,a4]
    swap d0
    add.w d0,[PictureWalk::FROM + Rectangle::LEFT,a2]
    add.w d0,[PictureWalk::FROM + Rectangle::RIGHT,a2]
    add.w d0,[QuickDrawGlobals::PATTERN_ORIGIN + Point::ACROSS,a4]
    move.l [PictureWalk::CLIP,a2],-[a7] ; and the region is mapped again
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l [a7],[PlayFrame::BLOCK,a6]
    bra.w CopyClip
    PlayLine:
    tst.b [PlayFrame::HAS_SAME,a6]
    bne.w PlayText
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PictureWalk::LINE_PEN,a2],d0
    ror.w #1,d7 ; <PictureCode::LINE_ON>'s bit
    bcs HasStart
    bsr.w ReadLong
    HasStart:
    move.l d0,[DrawingPort::PEN,a3]
    move.l d0,[PlayFrame::LINE_END,a6]
    movea.l [PlayFrame::WALK,a6],a2
    pea [DrawingPort::PEN,a3]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapPt,pc]
    ror.w #1,d7 ; <PictureCode::SHORT_LINE>'s bit
    bcs ShortLine
    bsr.w ReadLong
    move.l d0,[PlayFrame::LINE_END,a6]
    bra HasEnd
    ShortLine:
    bsr.w ReadSignedByte
    add.w d0,[PlayFrame::LINE_END + Point::ACROSS,a6]
    bsr.w ReadSignedByte
    add.w d0,[PlayFrame::LINE_END,a6]
    HasEnd:
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PlayFrame::LINE_END,a6],[PictureWalk::LINE_PEN,a2]
    pea [PlayFrame::LINE_END,a6]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapPt,pc]
    move.l [PlayFrame::LINE_END,a6],-[a7]
    movea.l [StdLineVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallLine
    movea.l d0,a0
    movea.l [DrawingRoutines::LINE,a0],a0
    CallLine:
    bra.w CallShape
    PlayText:
    andi.w #3,d7
    beq LongText
    ror.w #1,d7 ; <PictureCode::TEXT_ACROSS>'s bit
    bcc AcrossDone
    bsr.w ReadByte
    movea.l [PlayFrame::WALK,a6],a2
    add.w d0,[PictureWalk::TEXT_PEN + Point::ACROSS,a2]
    AcrossDone:
    ror.w #1,d7 ; <PictureCode::TEXT_DOWN>'s bit
    bcc HasTextStart
    bsr.w ReadByte
    movea.l [PlayFrame::WALK,a6],a2
    add.w d0,[PictureWalk::TEXT_PEN,a2]
    bra HasTextStart
    LongText:
    bsr.w ReadLong
    movea.l [PlayFrame::WALK,a6],a2
    move.l d0,[PictureWalk::TEXT_PEN,a2]
    HasTextStart:
    bsr.w ReadByte
    move.w d0,d6
    pea [PlayFrame::BUFFER,a6]
    move.w d6,-[a7]
    jsr [GetPictureData,pc]
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PictureWalk::TEXT_PEN,a2],[DrawingPort::PEN,a3]
    pea [DrawingPort::PEN,a3]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapPt,pc]
    move.w d6,-[a7]
    pea [PlayFrame::BUFFER,a6]
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PictureWalk::NUMERATORS,a2],-[a7]
    move.l [PictureWalk::DENOMINATORS,a2],-[a7]
    movea.l [StdTextVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallText
    movea.l d0,a0
    movea.l [a0],a0
    CallText:
    bra.w CallShape
    PlayRectangle:
    move.b d7,-[a7]
    bsr.w ReadRectangle
    movea.l [StdRectVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallRectangle
    movea.l d0,a0
    movea.l [DrawingRoutines::RECTANGLE,a0],a0
    CallRectangle:
    bra.w CallShape
    PlayRoundRectangle:
    move.b d7,-[a7]
    bsr.w ReadRectangle
    movea.l [PlayFrame::WALK,a6],a2
    move.l [PictureWalk::OVAL_SIZE,a2],-[a7]
    movea.l [StdRRectVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallRoundRectangle
    movea.l d0,a0
    movea.l [DrawingRoutines::ROUND_RECTANGLE,a0],a0
    CallRoundRectangle:
    bra.w CallShape
    PlayOval:
    move.b d7,-[a7]
    bsr.w ReadRectangle
    movea.l [StdOvalVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallOval
    movea.l d0,a0
    movea.l [DrawingRoutines::OVAL,a0],a0
    CallOval:
    bra.w CallShape
    PlayArc:
    move.b d7,-[a7]
    bsr.w ReadRectangle
    bsr.w ReadWord
    move.w d0,-[a7]
    bsr.w ReadWord
    move.w d0,-[a7]
    movea.l [StdArcVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallArc
    movea.l d0,a0
    movea.l [DrawingRoutines::ARC,a0],a0
    CallArc:
    bra.w CallShape
    PlayPolygon:
    bsr.w ReadBlock
    move.l [PlayFrame::BLOCK,a6],-[a7]
    movea.l [PlayFrame::WALK,a6],a2
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapPoly,pc]
    move.b d7,-[a7]
    move.l [PlayFrame::BLOCK,a6],-[a7]
    movea.l [StdPolyVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallPolygon
    movea.l d0,a0
    movea.l [DrawingRoutines::POLYGON,a0],a0
    CallPolygon:
    bra.w CallBlock
    PlayRegion:
    bsr.w ReadBlock
    move.l [PlayFrame::BLOCK,a6],-[a7]
    movea.l [PlayFrame::WALK,a6],a2
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapRgn,pc]
    move.b d7,-[a7]
    move.l [PlayFrame::BLOCK,a6],-[a7]
    movea.l [StdRgnVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallRegion
    movea.l d0,a0
    movea.l [DrawingRoutines::REGION,a0],a0
    CallRegion:
    bra.w CallBlock

    ; D7 says if there is a region of what to draw. First come the bytes of a line, the image's rectangle, the part to
    ; draw and where to.
    PlayImage:
    pea [PlayFrame::BITS + BitMap::ROW_BYTES,a6]
    move.w #BIT_MAP_BYTES - BitMap::ROW_BYTES + 16,-[a7]
    jsr [GetPictureData,pc]
    movea.l [PlayFrame::WALK,a6],a2
    pea [PlayFrame::TO,a6]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapRect,pc]
    pea [PlayFrame::BITS,a6]
    pea [PlayFrame::FROM,a6]
    pea [PlayFrame::TO,a6]
    bsr.w ReadWord
    move.w d0,-[a7]
    tst.w d7
    bne HasMask
    clr.l -[a7]
    bra ReadImage
    HasMask:
    bsr.w ReadBlock
    move.l [PlayFrame::BLOCK,a6],-[a7]
    move.l [PlayFrame::BLOCK,a6],[PlayFrame::MASK,a6]
    ReadImage:
    move.w [PlayFrame::BITS + BitMap::BOUNDS + Rectangle::BOTTOM,a6],d6
    sub.w [PlayFrame::BITS + BitMap::BOUNDS,a6],d6
    move.w d6,d5
    mulu [PlayFrame::BITS + BitMap::ROW_BYTES,a6],d5
    move.l d5,d0
    Trap NewHandle
    beq.w HasMemory
    movea.l [a7]+,a0
    Trap DisposHandle
    bra.w NoMemory
    HasMemory:
    Trap HLock
    move.l a0,[PlayFrame::BLOCK,a6]
    movea.l [PlayFrame::BLOCK,a6],a0
    tst.b [PlayFrame::HAS_SAME,a6]
    beq NotPacked
    move.l [a0],[PlayFrame::UNPACKED,a6]
    bra CountPacked
    NextPacked:
    bsr.w ReadByte
    pea [PlayFrame::BUFFER,a6]
    move.l [a7],[PlayFrame::PACKED,a6]
    move.w d0,-[a7]
    jsr [GetPictureData,pc]
    pea [PlayFrame::PACKED,a6]
    pea [PlayFrame::UNPACKED,a6]
    move.w [PlayFrame::BITS + BitMap::ROW_BYTES,a6],-[a7]
    jsr [UnpackBits,pc]
    CountPacked:
    dbf d6,NextPacked
    bra ImageRead
    NotPacked:
    move.l [a0],-[a7]
    move.w d5,-[a7]
    jsr [GetPictureData,pc]
    ImageRead:
    movea.l [PlayFrame::BLOCK,a6],a0
    move.l [a0],[PlayFrame::BITS,a6]
    movea.l [StdBitsVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallImage
    movea.l d0,a0
    movea.l [DrawingRoutines::IMAGE,a0],a0
    CallImage:
    jsr [a0]
    movea.l [PlayFrame::BLOCK,a6],a0
    Trap HUnlock
    tst.w d7
    beq.w FreeBlock
    bra.w FreeMask
    PlayComment:
    bsr.w ReadWord
    move.w d0,-[a7]
    tst.b d7
    bne LongComment
    clr.w -[a7]
    clr.l -[a7]
    movea.l [StdCommentVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallComment
    movea.l d0,a0
    movea.l [DrawingRoutines::COMMENT,a0],a0
    CallComment:
    bra.w CallShape
    LongComment:
    bsr.w ReadWord
    move.w d0,-[a7]
    clr.w d4
    bsr.w ReadBlockBytes
    move.l [PlayFrame::BLOCK,a6],-[a7]
    movea.l [StdCommentVector].w,a0
    move.l [DrawingPort::ROUTINES,a3],d0
    beq CallLongComment
    movea.l d0,a0
    movea.l [DrawingRoutines::COMMENT,a0],a0
    CallLongComment:
    bra.w CallBlock

    ; Nothing in the ROM goes here. It draws an icon at the top left of the screen, which says "Stolen from Apple
    ; Computer", and stops.
    ShowStolen:
    movea.l [a5],a0
    movea.l [QuickDrawGlobals::SCREEN,a0],a1
    move.w [QuickDrawGlobals::SCREEN + BitMap::ROW_BYTES,a0],d0
    lea [StolenIcon,pc],a0
    moveq #25 - 1,d1
    NextIconLine:
    move.l [a0]+,[a1]
    adda.w d0,a1
    dbf d1,NextIconLine
    Stop:
    bra Stop

    ;; An icon of 25 lines, each a long.
    StolenIcon:
    .byte $00, $00, $00, $00, $7E, $E9, $D2, $00, $44, $A9, $1A, $00, $74, $A9, $96, $10
    .byte $14, $A9, $12, $30, $74, $EF, $D2, $60, $00, $00, $00, $40, $77, $74, $43, $58
    .byte $45, $57, $C7, $FC, $77, $55, $4F, $FE, $46, $54, $4F, $F8, $45, $74, $4F, $F0
    .byte $00, $00, $0F, $F0, $77, $74, $EF, $F8, $55, $54, $8F, $FE, $77, $74, $CF, $FE
    .byte $54, $44, $87, $BC, $54, $47, $E3, $18, $00, $00, $00, $00, $77, $45, $D7, $FE
    .byte $45, $6D, $55, $4A, $45, $55, $D5, $6E, $45, $45, $15, $4C, $77, $45, $1D, $7A
    .byte $00, $00, $00, $00
    ReadSetting:
    move.l a3,-[a7]
    move.w d6,-[a7]
    jsr [GetPictureData,pc]
    bra.w Done

    ; Reads a byte to D0's low word, without a sign.
    ReadByte:
    clr.b -[a7]
    move.l a7,-[a7]
    move.w #1,-[a7]
    jsr [GetPictureData,pc]
    clr.w d0
    move.b [a7]+,d0
    rts

    ; Reads a byte to D0's low word, with its sign.
    ReadSignedByte:
    clr.b -[a7]
    move.l a7,-[a7]
    move.w #1,-[a7]
    jsr [GetPictureData,pc]
    move.b [a7]+,d0
    ext.w d0
    rts

    ; Reads a word to D0.
    ReadWord:
    clr.w -[a7]
    move.l a7,-[a7]
    move.w #2,-[a7]
    jsr [GetPictureData,pc]
    move.w [a7]+,d0
    rts

    ; Reads a long to D0.
    ReadLong:
    clr.l -[a7]
    move.l a7,-[a7]
    move.w #4,-[a7]
    jsr [GetPictureData,pc]
    move.l [a7]+,d0
    rts

    ; Reads a shape's rectangle, if it isn't the last one again, and puts the address of the mapped one on the stack.
    ReadRectangle:
    tst.b [PlayFrame::HAS_SAME,a6]
    bne SameRectangle
    movea.l [PlayFrame::WALK,a6],a2
    pea [a2]
    move.w #8,-[a7]
    jsr [GetPictureData,pc]
    SameRectangle:
    movea.l [PlayFrame::WALK,a6],a2
    move.l [a2],[PlayFrame::TO,a6]
    move.l [4,a2],[PlayFrame::TO + Rectangle::BOTTOM,a6]
    pea [PlayFrame::TO,a6]
    pea [PictureWalk::FROM,a2]
    pea [PictureWalk::TO,a2]
    jsr [MapRect,pc]
    movea.l [a7]+,a0
    pea [PlayFrame::TO,a6]
    jmp [a0]

    ; Reads a block that starts with its size to <PlayFrame::BLOCK>.
    ReadBlock:
    moveq #2,d4
    bsr ReadWord

    ; The same with the size in D0, and D4 0 if the block doesn't start with it: that writes the size, and then the data
    ; over it.
    ReadBlockBytes:
    ext.l d0
    move.l d0,d5
    Trap NewHandle
    bne.w NoMemory
    move.l a0,[PlayFrame::BLOCK,a6]
    Trap HLock
    movea.l [PlayFrame::BLOCK,a6],a0
    movea.l [a0],a0
    move.w d5,[a0]
    sub.w d4,d5
    pea [0,a0,d4.w]
    move.w d5,-[a7]
    jsr [GetPictureData,pc]
    movea.l [PlayFrame::BLOCK,a6],a0
    .if SE_ROM
    Trap HUnlock
    .else
    Trap HLock
    .endif
    rts

    ; Calls the port's routine. <CallBlock> then frees what was read.
    CallShape:
    jsr [a0]
    bra Done
    CallBlock:
    jsr [a0]
    bra FreeBlock
    FreeMask:
    movea.l [PlayFrame::MASK,a6],a0
    Trap DisposHandle
    FreeBlock:
    movea.l [PlayFrame::BLOCK,a6],a0
    Trap DisposHandle
    bra Done
    NoMemory:
    movea.l [PlayFrame::STACK,a6],a7
    clr.b [PlayFrame::RESULT,a6]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc
