; retrocore: style=strict
;; TOS: THE VDI'S TEXT
;;
;; The VDI's functions for text, its fonts and their sizes. A size that no font has is made from another one:
;; <ScaleStep> says how, and the workstation then has a header of its own, <Workstation::SCALED_FONT>, with the larger
;; or smaller distances. Tos.asm describes the system as a whole.

;; The VDI's function 8, `v_gtext`: draws text. <DrawFastText> does it when the font's characters are 8 pixels wide and
;; the text has no effects, isn't turned or scaled and starts at its place, and otherwise each character goes through
;; <DrawCharacter>. <DrawJustified> comes here too, with its text's room for blanks and letters set.
.proc DrawTextCall
    .enum Frame
        LOCALS = -$3C
        CHARACTER = -$3C
        IS_JUSTIFIED = -$3A
        KEPT_POINTS = -$38
        EXTENT = -$34
        SKEW_RIGHT = -$24
        SKEW_LEFT = -$22
        ABOVE = -$20
        BEFORE = -$1E
        KEPT_Y2 = -$1C
        KEPT_Y1 = -$1A
        KEPT_X2 = -$18
        KEPT_X1 = -$16
        GAP = -$14
        OUTLINE = -$12
        STEP_Y = -$10
        STEP_X = -$E
        UNDERLINE_Y = -$C
        UNDERLINE_X = -$A
        INDEX = -8
        LINE = -6
        COUNT = -4
        SETTINGS = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_WORDS,a0],[Frame::COUNT,a6]
    ble.w Return
    movea.l [CurrentFont],a5
    movea.l [CallControl],a0
    cmpi.w #11,[a0]
    beq Justified
    clr.w d0
    bra SetJustified
    Justified:
    moveq #1,d0

    ; `Frame::SETTINGS` gets a bit of anything that <DrawFastText> can't do.
    SetJustified:
    move.w d0,[Frame::IS_JUSTIFIED,a6]
    beq TakeEffects
    move.w #$FFFF,[Frame::SETTINGS,a6]
    bra TestThick
    TakeEffects:
    move.w [TextEffects],[Frame::SETTINGS,a6]

    ; What the effects need of the font.
    TestThick:
    btst #TextEffect::THICK,[TextEffects + 1]
    beq TestLight
    move.w [FontHeader::THICK_PIXELS,a5],[ThickPixels]
    TestLight:
    btst #TextEffect::LIGHT,[TextEffects + 1]
    beq TestSkewed
    move.w [FontHeader::LIGHT_MASK,a5],[LightMask]
    TestSkewed:
    btst #TextEffect::SKEWED,[TextEffects + 1]
    beq NotSkewed
    move.w [FontHeader::SKEW_LEFT,a5],[SkewLeft]
    move.w [FontHeader::SKEW_RIGHT,a5],[SkewRight]
    move.w [FontHeader::SKEW_MASK,a5],[SkewMask]
    bra TestOutlined
    NotSkewed:
    clr.w [SkewLeft]
    clr.w [SkewRight]
    TestOutlined:
    btst #TextEffect::OUTLINED,[TextEffects + 1]
    beq NotOutlined
    move.w #1,[Frame::OUTLINE,a6]
    bra GetGap
    NotOutlined:
    clr.w [Frame::OUTLINE,a6]

    ; The underline starts as many lines below the base line as it has lines itself, and `Frame::GAP` more. That is 1,
    ; or when the underline would leave the cell, 0, and -1 when the text has twice its size, so that it follows the
    ; base line at once. Up to TOS 1.04, that is only for the VDI's own typeface, and other fonts always have 1.
    GetGap:
    .if TOS_VERSION < $106
    cmpi.w #1,[a5]
    bne OneLine
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    .endif
    move.w [FontHeader::BOTTOM,a5],d0
    cmp.w [FontHeader::UNDERLINE_LINES,a5],d0
    bhi OneLine
    tst.w [Scales]
    beq NoGap
    cmpi.w #$FFFF,[ScaleStep]
    bne NoGap
    move.w #$FFFF,[Frame::GAP,a6]
    bra HasGap
    NoGap:
    clr.w [Frame::GAP,a6]
    HasGap:
    bra SetFont
    OneLine:
    move.w #1,[Frame::GAP,a6]
    SetFont:
    move.l [FontHeader::DATA,a5],[FontData]
    move.w [FontHeader::LINE_BYTES,a5],[FontBytes]

    ; Where the text's place is across it: `Frame::BEFORE` is the part of the text that is before it. <GetTextExtent>
    ; gives its length, which <DrawJustified> knows already.
    move.w [TextAlignX],d0
    or.w d0,[Frame::SETTINGS,a6]
    move.w [TextAlignX],d0
    bra.w GoToAlignment
    AlignLeft:
    clr.w [Frame::BEFORE,a6]
    bra.w GetSkew
    AlignCenter:
    tst.w [Frame::IS_JUSTIFIED,a6]
    bne HalveLength
    move.l [PointOutput],[Frame::KEPT_POINTS,a6]
    lea [Frame::EXTENT,a6],a0
    move.l a0,[PointOutput]
    bsr.w GetTextExtent
    move.l [Frame::KEPT_POINTS,a6],[PointOutput]
    movea.l [CallControl],a0
    clr.w [ControlArray::OUTPUT_POINTS,a0]
    HalveLength:
    move.w [TextLength],d0
    ext.l d0
    divs #2,d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[Frame::BEFORE,a6]
    bra GetSkew
    AlignRight:
    tst.w [Frame::IS_JUSTIFIED,a6]
    bne GetLength
    move.l [PointOutput],[Frame::KEPT_POINTS,a6]
    lea [Frame::EXTENT,a6],a0
    move.l a0,[PointOutput]
    bsr.w GetTextExtent
    move.l [Frame::KEPT_POINTS,a6],[PointOutput]
    movea.l [CallControl],a0
    clr.w [ControlArray::OUTPUT_POINTS,a0]
    GetLength:
    move.w [TextLength],d0
    move.w [Frame::OUTLINE,a6],d1
    asl.w #1,d1
    sub.w d1,d0
    move.w d0,[Frame::BEFORE,a6]
    bra GetSkew
    .if TOS_VERSION < $104
    bra GetSkew
    .endif
    GoToAlignment:
    tst.w d0
    beq.w AlignLeft
    cmp.w #1,d0
    beq.w AlignCenter
    cmp.w #2,d0
    beq AlignRight
    GetSkew:
    btst #TextEffect::SKEWED,[TextEffects + 1]
    beq NoSkew
    move.w [FontHeader::SKEW_LEFT,a5],[Frame::SKEW_LEFT,a6]
    move.w [FontHeader::SKEW_RIGHT,a5],[Frame::SKEW_RIGHT,a6]
    bra AlignLines
    NoSkew:
    clr.w [Frame::SKEW_LEFT,a6]
    clr.w [Frame::SKEW_RIGHT,a6]

    ; Which of the text's lines the place is on: `Frame::ABOVE` is the number of lines above it. What slanted text is
    ; moved by on this line counts too.
    AlignLines:
    move.w [TextAlignY],d0
    bra.w GoToLine
    OnBaseLine:
    move.w [FontHeader::TOP,a5],[Frame::ABOVE,a6]
    move.w [Frame::SKEW_LEFT,a6],d0
    add.w d0,[Frame::BEFORE,a6]
    bra.w Place
    OnHalfLine:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a5],d0
    sub.w [FontHeader::HALF,a5],d0
    move.w d0,[Frame::ABOVE,a6]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::HALF,a5],d0
    mulu [Frame::SKEW_RIGHT,a6],d0
    swap d0
    clr.w d0
    swap d0
    divu [FontHeader::TOP,a5],d0
    add.w d0,[Frame::BEFORE,a6]
    bra.w Place
    OnAscentLine:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a5],d0
    sub.w [FontHeader::ASCENT,a5],d0
    move.w d0,[Frame::ABOVE,a6]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::ASCENT,a5],d0
    mulu [Frame::SKEW_RIGHT,a6],d0
    swap d0
    clr.w d0
    swap d0
    divu [FontHeader::TOP,a5],d0
    add.w d0,[Frame::BEFORE,a6]
    bra Place
    OnBottomLine:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a5],d0
    add.w [FontHeader::BOTTOM,a5],d0
    move.w d0,[Frame::ABOVE,a6]
    bra Place
    OnDescentLine:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a5],d0
    add.w [FontHeader::DESCENT,a5],d0
    move.w d0,[Frame::ABOVE,a6]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::DESCENT,a5],d0
    mulu [Frame::SKEW_LEFT,a6],d0
    swap d0
    clr.w d0
    swap d0
    divu [FontHeader::BOTTOM,a5],d0
    add.w d0,[Frame::BEFORE,a6]
    bra Place
    OnTopLine:
    clr.w [Frame::ABOVE,a6]
    move.w [Frame::SKEW_LEFT,a6],d0
    add.w [Frame::SKEW_RIGHT,a6],d0
    add.w d0,[Frame::BEFORE,a6]
    .if TOS_VERSION < $104
    bra Place
    .endif
    bra Place
    GoToLine:
    cmp.w #5,d0
    bhi Place
    asl.w #2,d0
    movea.w d0,a0
    adda.l #LineParts,a0
    movea.l [a0],a0
    jmp [a0]

    ; For each angle, where the first character goes, the underline's start, and the way to its next line. The
    ; character's place is its left upper corner, but at 90 degrees the line below it, and at 180 degrees the column
    ; right of it: <DrawCharacter> takes the width off.
    Place:
    movea.l [PointInput],a4
    move.w [TextAngle],d0
    or.w d0,[Frame::SETTINGS,a6]
    move.w [TextAngle],d0
    bra.w GoToAngle
    AtRight:
    move.w [a4],d0
    sub.w [Frame::BEFORE,a6],d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextX]
    move.w d0,[Frame::UNDERLINE_X,a6]
    move.w [2,a4],d0
    sub.w [Frame::ABOVE,a6],d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextY]
    add.w [FontHeader::TOP,a5],d0
    add.w [FontHeader::UNDERLINE_LINES,a5],d0
    add.w [Frame::GAP,a6],d0
    move.w d0,[Frame::UNDERLINE_Y,a6]
    clr.w [Frame::STEP_X,a6]
    move.w #1,[Frame::STEP_Y,a6]
    bra.w Draw
    AtTop:
    move.w [a4],d0
    sub.w [Frame::ABOVE,a6],d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextX]
    add.w [FontHeader::TOP,a5],d0
    add.w [FontHeader::UNDERLINE_LINES,a5],d0
    add.w [Frame::GAP,a6],d0
    move.w d0,[Frame::UNDERLINE_X,a6]
    move.w [2,a4],d0
    add.w [Frame::BEFORE,a6],d0
    add.w [Frame::OUTLINE,a6],d0
    addq.w #1,d0
    move.w d0,[TextY]
    move.w d0,[Frame::UNDERLINE_Y,a6]
    move.w #1,[Frame::STEP_X,a6]
    clr.w [Frame::STEP_Y,a6]
    bra.w Draw
    AtLeft:
    move.w [a4],d0
    add.w [Frame::BEFORE,a6],d0
    add.w [Frame::OUTLINE,a6],d0
    addq.w #1,d0
    move.w d0,[TextX]
    move.w d0,[Frame::UNDERLINE_X,a6]
    move.w [2,a4],d0
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [FontHeader::TOP,a5],d1
    add.w [FontHeader::BOTTOM,a5],d1
    sub.w [Frame::ABOVE,a6],d1
    sub.w d1,d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextY]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::BOTTOM,a5],d0
    add.w [TextY],d0
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [FontHeader::UNDERLINE_LINES,a5],d1
    add.w [Frame::GAP,a6],d1
    sub.w d1,d0
    move.w d0,[Frame::UNDERLINE_Y,a6]
    clr.w [Frame::STEP_X,a6]
    move.w #$FFFF,[Frame::STEP_Y,a6]
    .if TOS_VERSION < $104
    bra.w Draw
    .else
    bra Draw
    .endif
    AtBottom:
    move.w [a4],d0
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [FontHeader::TOP,a5],d1
    add.w [FontHeader::BOTTOM,a5],d1
    sub.w [Frame::ABOVE,a6],d1
    sub.w d1,d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextX]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::BOTTOM,a5],d0
    add.w [TextX],d0
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [FontHeader::UNDERLINE_LINES,a5],d1
    add.w [Frame::GAP,a6],d1
    sub.w d1,d0
    move.w d0,[Frame::UNDERLINE_X,a6]
    move.w [2,a4],d0
    sub.w [Frame::BEFORE,a6],d0
    sub.w [Frame::OUTLINE,a6],d0
    move.w d0,[TextY]
    move.w d0,[Frame::UNDERLINE_Y,a6]
    move.w #$FFFF,[Frame::STEP_X,a6]
    clr.w [Frame::STEP_Y,a6]
    .if TOS_VERSION < $104
    bra Draw
    .endif
    bra Draw
    GoToAngle:
    tst.w d0
    beq.w AtRight
    cmp.w #ANGLE_90,d0
    beq.w AtTop
    cmp.w #ANGLE_180,d0
    beq.w AtLeft
    cmp.w #ANGLE_270,d0
    beq AtBottom
    Draw:
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::TEXT_COLOR,a0],[TextFront]
    move.w [FontHeader::HEIGHT,a5],[TextHeight]
    tst.w [Scales]
    bne DrawEach
    tst.w [Frame::SETTINGS,a6]
    bne DrawEach
    btst #FontFlag::IS_MONOSPACED,[FontHeader::FLAGS + 1,a5]
    beq DrawEach
    cmpi.w #8,[FontHeader::WIDEST_CELL,a5]
    bne DrawEach
    jsr [DrawFastText]
    tst.w d0
    bne.w Return

    ; Character by character. One that the font hasn't got becomes a question mark.
    DrawEach:
    move.w #$7FFF,[ScaleSum]
    clr.w [Frame::INDEX,a6]
    bra.w TestEnd
    NextCharacter:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l [IntegerInput],a0
    move.w [a0],[Frame::CHARACTER,a6]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::FIRST,a5],d0
    cmp.w [Frame::CHARACTER,a6],d0
    bhi UseQuestionMark
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::LAST,a5],d0
    cmp.w [Frame::CHARACTER,a6],d0
    bcc GetPlace
    UseQuestionMark:
    move.w #'?',[Frame::CHARACTER,a6]
    GetPlace:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::FIRST,a5],d0
    sub.w d0,[Frame::CHARACTER,a6]
    movea.w [Frame::CHARACTER,a6],a0
    adda.l a0,a0
    adda.l [FontHeader::PLACES,a5],a0
    move.w [a0],[SourceX]
    movea.l [FontHeader::PLACES,a5],a0
    movea.w [Frame::CHARACTER,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    clr.w d0
    move.w [0,a0,a1.l],d0
    sub.w [SourceX],d0
    move.w d0,[TextWidth]
    clr.w [SourceY]
    move.w [FontHeader::HEIGHT,a5],[TextHeight]
    jsr [DrawCharacter]
    movea.l [CurrentFont],a5

    ; The room that justified text gets.
    tst.w [Frame::IS_JUSTIFIED,a6]
    beq.w AddOffset
    move.w [LetterX],d0
    add.w d0,[TextX]
    move.w [LetterY],d0
    add.w d0,[TextY]
    tst.w [LetterRest]
    beq TestBlank
    move.w [LetterRestX],d0
    add.w d0,[TextX]
    move.w [LetterRestY],d0
    add.w d0,[TextY]
    subq.w #1,[LetterRest]
    TestBlank:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l [IntegerInput],a0
    cmpi.w #32,[a0]
    bne AddOffset
    move.w [SpaceX],d0
    add.w d0,[TextX]
    move.w [SpaceY],d0
    add.w d0,[TextY]
    tst.w [SpaceRest]
    beq AddOffset
    move.w [SpaceRestX],d0
    add.w d0,[TextX]
    move.w [SpaceRestY],d0
    add.w d0,[TextY]
    subq.w #1,[SpaceRest]

    ; The font's own byte for the character moves the next one. `vqt_width` reads two bytes for each character from the
    ; same table.
    AddOffset:
    btst #FontFlag::HAS_OFFSETS,[FontHeader::FLAGS + 1,a5]
    beq CountCharacter
    movea.w [Frame::CHARACTER,a6],a0
    movea.l [FontHeader::OFFSETS,a5],a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    add.w d0,[TextX]
    CountCharacter:
    addq.w #1,[Frame::INDEX,a6]
    TestEnd:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::COUNT,a6],d0
    blt.w NextCharacter

    ; The underline, from its start to where the next character would be.
    btst #TextEffect::UNDERLINED,[TextEffects + 1]
    beq.w Return
    move.w [Frame::UNDERLINE_X,a6],[X1]
    move.w [Frame::UNDERLINE_Y,a6],[Y1]
    move.w [TextAngle],d0
    ext.l d0
    divs #ANGLE_180,d0
    swap d0
    tst.w d0
    bne Upright
    move.w [TextX],[X2]
    move.w [Y1],[Y2]
    bra ChooseMask
    Upright:
    move.w [X1],[X2]
    move.w [TextY],[Y2]
    ChooseMask:
    btst #TextEffect::LIGHT,[TextEffects + 1]
    beq Solid
    movea.l [CurrentFont],a0
    move.w [FontHeader::LIGHT_MASK,a0],[LineMask]
    bra SetColor
    Solid:
    move.w #$FFFF,[LineMask]
    SetColor:
    move.w [TextFront],[Frame::CHARACTER,a6]
    move.w [Frame::CHARACTER,a6],d0
    and.w #1,d0
    move.w d0,[ColorBit0]
    move.w [Frame::CHARACTER,a6],d0
    and.w #2,d0
    move.w d0,[ColorBit1]
    move.w [Frame::CHARACTER,a6],d0
    and.w #4,d0
    move.w d0,[ColorBit2]
    move.w [Frame::CHARACTER,a6],d0
    and.w #8,d0
    move.w d0,[ColorBit3]
    movea.l [CurrentFont],a0
    move.w [FontHeader::UNDERLINE_LINES,a0],[Frame::COUNT,a6]
    clr.w [Frame::LINE,a6]
    bra.w TestLine
    NextLine:
    tst.w [Clips]
    beq DrawWhole
    move.w [X1],[Frame::KEPT_X1,a6]
    move.w [X2],[Frame::KEPT_X2,a6]
    move.w [Y1],[Frame::KEPT_Y1,a6]
    move.w [Y2],[Frame::KEPT_Y2,a6]
    jsr [ClipLine]
    tst.w d0
    beq RestoreEnds
    jsr [DrawLine]
    RestoreEnds:
    move.w [Frame::KEPT_X1,a6],[X1]
    move.w [Frame::KEPT_X2,a6],[X2]
    move.w [Frame::KEPT_Y1,a6],[Y1]
    move.w [Frame::KEPT_Y2,a6],[Y2]
    bra StepLine
    DrawWhole:
    jsr [DrawLine]
    StepLine:
    move.w [Frame::STEP_X,a6],d0
    add.w d0,[X1]
    move.w [Frame::STEP_X,a6],d0
    add.w d0,[X2]
    move.w [Frame::STEP_Y,a6],d0
    add.w d0,[Y1]
    move.w [Frame::STEP_Y,a6],d0
    add.w d0,[Y2]

    ; The mask turns by a pixel with each line, but its highest bit also stays when it is set: from the third line on,
    ; light underlines get darker.
    btst #0,[LineMask + 1]
    beq ShiftMask
    move.w [LineMask],d0
    asr.w #1,d0
    or.w #$8000,d0
    move.w d0,[LineMask]
    bra CountLine
    ShiftMask:
    move.w [LineMask],d0
    asr.w #1,d0
    move.w d0,[LineMask]
    CountLine:
    addq.w #1,[Frame::LINE,a6]
    TestLine:
    move.w [Frame::LINE,a6],d0
    cmp.w [Frame::COUNT,a6],d0
    blt.w NextLine
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Goes through the fonts in <FontLists>: finds the one to start with, the smallest and the largest size, and the number
;; of sizes and typefaces, and brings each font's words into the processor's order.
.proc StartFonts
    .enum Frame
        LOCALS = -6
        FACE = -6
        FACES = -4
        SIZES = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    move.w #$7FFF,[DeviceSizes]
    move.w #$7FFF,[LowestCharacter]
    clr.w [WidestCharacter]
    clr.w [HighestCharacter]
    move.l #Font6x6,[FontLists]
    clr.l [LoadedFonts]
    clr.l [FontListsEnd]
    move.w [Font6x6],[Frame::FACE,a6]
    movea.l #FontLists,a4
    clr.w [Frame::SIZES,a6]
    clr.w [Frame::FACES,a6]
    bra.w NextList
    NextFont:
    btst #FontFlag::IS_DEFAULT,[FontHeader::FLAGS + 1,a5]
    beq TestFace
    move.l a5,[DefaultFont]
    TestFace:
    move.w [a5],d0
    cmp.w [Frame::FACE,a6],d0
    beq TestSize
    addq.w #1,[Frame::FACES,a6]
    move.w [a5],[Frame::FACE,a6]

    ; The sizes are those of the VDI's own typeface.
    TestSize:
    cmpi.w #1,[a5]
    bne TestOrder
    move.w [DeviceSizes],d0
    cmp.w [FontHeader::WIDEST_CHARACTER,a5],d0
    bls TestLowest
    move.w [FontHeader::WIDEST_CHARACTER,a5],[DeviceSizes]
    TestLowest:
    move.w [LowestCharacter],d0
    cmp.w [FontHeader::TOP,a5],d0
    bls TestWidest
    move.w [FontHeader::TOP,a5],[LowestCharacter]
    TestWidest:
    move.w [WidestCharacter],d0
    cmp.w [FontHeader::WIDEST_CHARACTER,a5],d0
    bcc TestHighest
    move.w [FontHeader::WIDEST_CHARACTER,a5],[WidestCharacter]
    TestHighest:
    move.w [HighestCharacter],d0
    cmp.w [FontHeader::TOP,a5],d0
    bcc CountSize
    move.w [FontHeader::TOP,a5],[HighestCharacter]
    CountSize:
    addq.w #1,[Frame::SIZES,a6]
    TestOrder:
    btst #FontFlag::IS_MOTOROLA,[FontHeader::FLAGS + 1,a5]
    bne GoOn
    move.l [FontHeader::DATA,a5],[FontData]
    move.w [FontHeader::LINE_BYTES,a5],[FontBytes]
    move.w [FontHeader::HEIGHT,a5],[TextHeight]
    jsr [SwapFontBytes]
    GoOn:
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    bne.w NextFont
    NextList:
    movea.l [a4]+,a5
    move.l a5,d0
    bne.w NextFont

    ; One more than was counted, as the first typeface isn't.
    move.w [Frame::SIZES,a6],[DeviceTextSizes]
    addq.w #1,[Frame::FACES,a6]
    move.w [Frame::FACES,a6],d0
    move.w d0,[DeviceFaces]
    move.w d0,[FontCount]
    move.l [DefaultFont],[CurrentFont]
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 12, `vst_height`: sets the height of the text, from the base line to the top of the cell. It takes
;; the largest font of the typeface that isn't higher, or the first one, and makes the size that was asked for from it.
.proc SetTextHeight
    .enum Frame
        LOCALS = -4
        NEXT_LIST = -4
    .endenum
    ; D6: the height. D7: the face.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [CurrentFont],a0
    move.w [a0],d7
    movea.l [CurrentWorkstation],a0
    clr.w [Workstation::SIZES_IN_POINTS,a0]
    move.l #FontLists,[Frame::NEXT_LIST,a6]
    bra NextList
    FindFace:
    cmp.w [a5],d7
    beq HasFace
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    bne FindFace
    NextList:
    movea.l [Frame::NEXT_LIST,a6],a0
    movea.l [a0],a5
    move.l a5,d0
    addq.l #4,[Frame::NEXT_LIST,a6]
    tst.l d0
    bne FindFace
    HasFace:
    movea.l a5,a4
    movea.l [PointInput],a0
    move.w [2,a0],d6
    movea.l [CurrentWorkstation],a0
    tst.w [Workstation::RAW_POINTS,a0]
    bne TestSize
    move.w [LastLine],d0
    addq.w #1,d0
    sub.w d6,d0
    move.w d0,d6
    TestSize:
    bra TestHeight
    NextSize:
    movea.l a5,a4
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    beq NextListOfSizes
    TestHeight:
    cmp.w [FontHeader::TOP,a5],d6
    bcs NextListOfSizes
    cmp.w [a5],d7
    beq NextSize
    NextListOfSizes:
    movea.l [Frame::NEXT_LIST,a6],a0
    movea.l [a0],a5
    move.l a5,d0
    addq.l #4,[Frame::NEXT_LIST,a6]
    tst.l d0
    bne TestSize

    ; A size that isn't the font's own.
    move.l a4,d0
    move.l d0,[CurrentFont]
    movea.l [CurrentWorkstation],a1
    move.l d0,[Workstation::FONT,a1]
    movea.l [CurrentWorkstation],a0
    clr.w [Workstation::SCALES_TEXT,a0]
    cmp.w [FontHeader::TOP,a4],d6
    beq Answer
    move.l [CurrentWorkstation],-[a7]
    move.w d6,-[a7]
    move.w [FontHeader::TOP,a4],-[a7]
    jsr [GetScaleStep]
    addq.l #4,a7
    movea.l [a7]+,a0
    move.w d0,[8,a0]
    move.w d0,[ScaleStep]
    movea.l [CurrentWorkstation],a0
    move.w [ScalesUp],[Workstation::SCALES_UP,a0]
    bsr MakeScaledHeader
    movea.l [CurrentFont],a4
    Answer:
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_POINTS,a0]
    movea.l [PointOutput],a3
    move.w [FontHeader::WIDEST_CHARACTER,a4],[a3]+
    move.w [FontHeader::TOP,a4],d6
    move.w d6,[a3]+
    move.w [FontHeader::WIDEST_CELL,a4],[a3]+
    move.w d6,d0
    add.w [FontHeader::BOTTOM,a4],d0
    addq.w #1,d0
    move.w d0,[a3]+
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; Copies a typeface's name.
;; In: a7 = the stack, with the return address, and the addresses to copy from and to, longs
.proc CopyName
    .enum Frame
        FROM = 8
        TO = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::FROM,a6],a5
    movea.l [Frame::TO,a6],a4
    clr.w d7
    bra TestEnd
    Next:
    move.b [a5]+,[a4]+
    addq.w #1,d7
    TestEnd:
    cmp.w #32,d7
    blt Next
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Makes <Workstation::SCALED_FONT> from the workstation's font and <ScaleStep>, and has the workstation use it. The
;; size in points is always written as twice the font's, which is only right when the text's size is doubled.
;; Out: CurrentFont = the new header
.proc MakeScaledHeader
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a5
    movea.l [Workstation::FONT,a5],a4
    lea [Workstation::SCALED_FONT,a5],a3
    move.w [a4],[a3]
    move.w [FontHeader::POINTS,a4],d0
    asl.w #1,d0
    move.w d0,[FontHeader::POINTS,a3]
    .if TOS_VERSION < $104
    move.l a3,[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    .else
    pea [FontHeader::NAME,a3]
    pea [FontHeader::NAME,a4]
    .endif
    bsr CopyName
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
    move.w [FontHeader::FIRST,a4],[FontHeader::FIRST,a3]
    move.w [FontHeader::LAST,a4],[FontHeader::LAST,a3]

    ; At twice the size these distances get one line more, as the base line is the lower of its two.
    cmpi.w #$FFFF,[ScaleStep]
    bne ScaleThem
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a4],d0
    lsl.w #1,d0
    addq.w #1,d0
    move.w d0,[FontHeader::TOP,a3]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::ASCENT,a4],d0
    lsl.w #1,d0
    addq.w #1,d0
    move.w d0,[FontHeader::ASCENT,a3]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::HALF,a4],d0
    lsl.w #1,d0
    addq.w #1,d0
    move.w d0,[FontHeader::HALF,a3]
    bra ScaleOthers
    ScaleThem:
    move.w [FontHeader::TOP,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::TOP,a3]
    move.w [FontHeader::ASCENT,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::ASCENT,a3]
    move.w [FontHeader::HALF,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::HALF,a3]
    ScaleOthers:
    move.w [FontHeader::DESCENT,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::DESCENT,a3]
    move.w [FontHeader::BOTTOM,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::BOTTOM,a3]
    move.w [FontHeader::WIDEST_CHARACTER,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::WIDEST_CHARACTER,a3]
    move.w [FontHeader::WIDEST_CELL,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::WIDEST_CELL,a3]
    move.w [FontHeader::SKEW_LEFT,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::SKEW_LEFT,a3]
    move.w [FontHeader::SKEW_RIGHT,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::SKEW_RIGHT,a3]
    move.w [FontHeader::THICK_PIXELS,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::THICK_PIXELS,a3]
    move.w [FontHeader::UNDERLINE_LINES,a4],[a7]
    jsr [ScaleLength]
    move.w d0,[FontHeader::UNDERLINE_LINES,a3]
    move.w [FontHeader::LIGHT_MASK,a4],[FontHeader::LIGHT_MASK,a3]
    move.w [FontHeader::SKEW_MASK,a4],[FontHeader::SKEW_MASK,a3]
    move.w [FontHeader::FLAGS,a4],[FontHeader::FLAGS,a3]
    move.l [FontHeader::OFFSETS,a4],[FontHeader::OFFSETS,a3]
    move.l [FontHeader::PLACES,a4],[FontHeader::PLACES,a3]
    move.l [FontHeader::DATA,a4],[FontHeader::DATA,a3]
    move.w [FontHeader::LINE_BYTES,a4],[FontHeader::LINE_BYTES,a3]
    move.w [FontHeader::HEIGHT,a4],[FontHeader::HEIGHT,a3]
    move.w #1,[Workstation::SCALES_TEXT,a5]
    move.l a3,d0
    move.l d0,[CurrentFont]
    move.l d0,[Workstation::FONT,a5]
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 107, `vst_point`: sets the size of the text in points. It takes the largest font of the typeface
;; that isn't larger, or the first one, or one at twice its size when that comes nearer.
.proc SetTextPoints
    .enum Frame
        LOCALS = -$A
        TO_DOUBLE = -$A
        NEXT_LIST = -6
        FACE = -2
    .endenum
    ; D6: the address of the size. D7: the points.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [CurrentFont],a0
    move.w [a0],[Frame::FACE,a6]
    movea.l [CurrentWorkstation],a0
    move.w #1,[Workstation::SIZES_IN_POINTS,a0]
    move.l #FontLists,[Frame::NEXT_LIST,a6]
    bra NextList
    FindFace:
    move.w [a5],d0
    cmp.w [Frame::FACE,a6],d0
    beq HasFace
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    bne FindFace
    NextList:
    movea.l [Frame::NEXT_LIST,a6],a0
    movea.l [a0],a5
    move.l a5,d0
    addq.l #4,[Frame::NEXT_LIST,a6]
    tst.l d0
    bne FindFace
    HasFace:
    movea.l a5,a4
    move.l a4,[Frame::TO_DOUBLE,a6]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    ToFirst:
    bra TestSize
    NextSize:
    movea.l a5,a4
    move.w d6,d0
    asl.w #1,d0
    cmp.w d0,d7
    blt GoOn
    move.l a5,[Frame::TO_DOUBLE,a6]
    GoOn:
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    beq NextListOfSizes
    TestSize:
    move.w [FontHeader::POINTS,a5],d6
    move.w d6,d0
    cmp.w d0,d7
    blt NextListOfSizes
    move.w [a5],d0
    cmp.w [Frame::FACE,a6],d0
    beq NextSize
    NextListOfSizes:
    movea.l [Frame::NEXT_LIST,a6],a0
    movea.l [a0],a5
    move.l a5,d0
    addq.l #4,[Frame::NEXT_LIST,a6]
    tst.l d0
    bne ToFirst
    movea.l [CurrentWorkstation],a0
    move.l a4,d0
    move.l d0,[Workstation::FONT,a0]
    move.l d0,[CurrentFont]
    movea.l [CurrentWorkstation],a0
    clr.w [Workstation::SCALES_TEXT,a0]

    ; A font of half the size, if it gives more than the other.
    cmp.w [FontHeader::POINTS,a4],d7
    beq Answer
    movea.l [Frame::TO_DOUBLE,a6],a0
    move.w [FontHeader::POINTS,a0],d6
    asl.w #1,d6
    cmp.w [FontHeader::POINTS,a4],d6
    ble Answer
    cmp.w d7,d6
    bgt Answer
    movea.l [CurrentWorkstation],a0
    moveq #-1,d0
    move.w d0,[Workstation::SCALE_STEP,a0]
    move.w d0,[ScaleStep]
    movea.l [CurrentWorkstation],a0
    move.w #1,[Workstation::SCALES_UP,a0]
    movea.l [CurrentWorkstation],a0
    move.l [Frame::TO_DOUBLE,a6],[Workstation::FONT,a0]
    bsr.w MakeScaledHeader
    movea.l [CurrentFont],a4
    Answer:
    movea.l [CallControl],a3
    move.w #1,[ControlArray::OUTPUT_WORDS,a3]
    move.w #2,[ControlArray::OUTPUT_POINTS,a3]
    movea.l [IntegerOutput],a0
    move.w [FontHeader::POINTS,a4],[a0]
    movea.l [PointOutput],a3
    move.w [FontHeader::WIDEST_CHARACTER,a4],[a3]+
    move.w [FontHeader::TOP,a4],d7
    move.w d7,[a3]+
    move.w [FontHeader::WIDEST_CELL,a4],[a3]+
    move.w d7,d0
    add.w [FontHeader::BOTTOM,a4],d0
    addq.w #1,d0
    move.w d0,[a3]+
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 106, `vst_effects`: sets the effects of the text, <TextEffect>.
.proc SetTextEffects
    link a6,#-4
    movea.l [IntegerInput],a0
    move.w [a0],d0
    and.w [DeviceEffects],d0
    movea.l [CurrentWorkstation],a1
    move.w d0,[Workstation::TEXT_EFFECTS,a1]
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    unlk a6
    rts
.endproc

;; The VDI's function 39, `vst_alignment`: sets where a text's place is on it: across it <TextAlign>, and down it 0 for
;; the base line, 1 for the top of the small letters, 2 for that of the high ones, 3 for the bottom of the cell, 4 for
;; the lowest part of a letter, and 5 for the top of the cell.
.proc SetTextAlignment
    ; D7: the value.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a3
    movea.l [IntegerInput],a4
    movea.l [IntegerOutput],a5
    move.w [a4]+,d7
    tst.w d7
    blt UseLeft
    cmp.w #2,d7
    ble SetAcross
    UseLeft:
    clr.w d7
    SetAcross:
    move.w d7,d0
    move.w d0,[a5]+
    move.w d0,[Workstation::TEXT_ALIGN_X,a3]
    move.w [a4],d7
    tst.w d7
    blt UseBaseLine
    cmp.w #5,d7
    ble SetDown
    UseBaseLine:
    clr.w d7
    SetDown:
    move.w d7,d0
    move.w d0,[a5]
    move.w d0,[Workstation::TEXT_ALIGN_Y,a3]
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 13, `vst_rotation`: sets the angle of the text, rounded to a multiple of 90 degrees. From 315
;; degrees on it becomes 360 and not 0, which <DrawTextCall> has no place for: the text comes out where the last one
;; ended.
.proc SetTextAngle
    link a6,#-4
    movea.l [IntegerInput],a0
    move.w [a0],d0
    add.w #ANGLE_45,d0
    ext.l d0
    divs #ANGLE_90,d0
    muls #ANGLE_90,d0
    movea.l [CurrentWorkstation],a1
    move.w d0,[a1]
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    unlk a6
    rts
.endproc

;; The VDI's function 21, `vst_font`: sets the typeface, and with it the size as before. One that there isn't becomes
;; the VDI's own. With coordinates that count from the bottom, <SetTextHeight> takes the size as a line of the screen,
;; and a wrong one comes out.
.proc SetTypeface
    .enum Frame
        LOCALS = -$16
        KEPT_POINTS = -$16
        SIZE = -$12
        HEIGHT = -$10
        KEPT_ANSWERS = -$A
        POINTS = -6
        KEPT_WORDS = -4
    .endenum
    ; D7: the face.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [CurrentFont],a5
    move.w [FontHeader::POINTS,a5],[Frame::POINTS,a6]
    move.w [FontHeader::TOP,a5],[Frame::HEIGHT,a6]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    movea.l #FontLists,a4
    bra NextList
    FindFace:
    cmp.w [a5],d7
    beq HasFace
    movea.l [FontHeader::NEXT,a5],a5
    move.l a5,d0
    bne FindFace
    NextList:
    movea.l [a4]+,a5
    move.l a5,d0
    bne FindFace
    movea.l #Font6x6,a5
    HasFace:
    move.l a5,d0
    move.l d0,[CurrentFont]
    movea.l [CurrentWorkstation],a1
    move.l d0,[Workstation::FONT,a1]

    ; The two functions work on words here.
    move.l [IntegerInput],[Frame::KEPT_WORDS,a6]
    move.l [PointInput],[Frame::KEPT_POINTS,a6]
    move.l [PointOutput],[Frame::KEPT_ANSWERS,a6]
    lea [Frame::POINTS,a6],a0
    move.l a0,[IntegerInput]
    lea [Frame::SIZE,a6],a0
    move.l a0,[PointOutput]
    move.l a0,d0
    move.l d0,[PointInput]
    movea.l [CurrentWorkstation],a0
    tst.w [Workstation::SIZES_IN_POINTS,a0]
    beq SetHeight
    bsr.w SetTextPoints
    bra Restore
    SetHeight:
    bsr.w SetTextHeight
    Restore:
    move.l [Frame::KEPT_WORDS,a6],[IntegerInput]
    move.l [Frame::KEPT_POINTS,a6],[PointInput]
    move.l [Frame::KEPT_ANSWERS,a6],[PointOutput]
    movea.l [CallControl],a0
    clr.w [ControlArray::OUTPUT_POINTS,a0]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a0
    movea.l [CurrentFont],a1
    move.w [a1],[a0]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 22, `vst_color`: sets the color of text.
.proc SetTextColor
    ; D7: the color.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w [DeviceColors],d7
    bge SetColor
    tst.w d7
    bge SetOutputWords
    SetColor:
    moveq #1,d7
    SetOutputWords:
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    movea.l [CurrentWorkstation],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorNumbers,a1
    move.w [a1],[Workstation::TEXT_COLOR,a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 38, `vqt_attributes`: tells the typeface, the color, the angle, the alignment and how to draw, and
;; as points the sizes of characters and cells. The last word is <WriteModes>, one less than what `vswr_mode` was given,
;; unlike in the functions 35 to 37.
.proc GetTextSettings
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a3
    movea.l [CurrentFont],a4
    movea.l [IntegerOutput],a5
    move.w [a4],[a5]+
    movea.w [Workstation::TEXT_COLOR,a3],a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]+
    move.w [a3],[a5]+
    move.w [Workstation::TEXT_ALIGN_X,a3],[a5]+
    move.w [Workstation::TEXT_ALIGN_Y,a3],[a5]+
    move.w [Workstation::WRITE_MODE,a3],[a5]
    movea.l [PointOutput],a5
    move.w [FontHeader::WIDEST_CHARACTER,a4],[a5]+
    move.w [FontHeader::TOP,a4],d7
    move.w d7,[a5]+
    move.w [FontHeader::WIDEST_CELL,a4],[a5]+
    move.w d7,d0
    add.w [FontHeader::BOTTOM,a4],d0
    addq.w #1,d0
    move.w d0,[a5]
    movea.l [CallControl],a5
    move.w #2,[ControlArray::OUTPUT_POINTS,a5]
    move.w #6,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 116, `vqt_extent`: tells the four corners of the box that a text needs, counterclockwise from the
;; left lower one of the text, with the coordinates counted from the box's corner upwards.
;; Out: TextLength, TextLines = the text's length and its lines
.proc GetTextExtent
    .enum Frame
        LOCALS = -2
        COUNT = -2
    .endenum
    ; D5: the first. D6: the character. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [CurrentFont],a4
    movea.l [IntegerInput],a5
    clr.w [TextLength]
    move.w [FontHeader::FIRST,a4],d5
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_WORDS,a0],[Frame::COUNT,a6]
    clr.w d7
    bra TestEnd
    NextCharacter:
    move.w [a5]+,d6
    sub.w d5,d6
    movea.l [FontHeader::PLACES,a4],a0
    movea.w d6,a1
    addq.w #1,a1
    adda.l a1,a1
    clr.w d0
    move.w [0,a0,a1.l],d0
    movea.w d6,a1
    adda.l a1,a1
    adda.l [FontHeader::PLACES,a4],a1
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [a1],d1
    sub.w d1,d0
    add.w d0,[TextLength]
    addq.w #1,d7
    TestEnd:
    cmp.w [Frame::COUNT,a6],d7
    blt NextCharacter
    tst.w [Scales]
    beq AddThickness
    cmpi.w #$FFFF,[ScaleStep]
    bne Scale
    asl [TextLength]
    bra AddThickness
    Scale:
    move.w [TextLength],[a7]
    jsr [ScaleLength]
    move.w d0,[TextLength]

    ; A font whose characters are all equally wide has the room for thick text in its cells.
    AddThickness:
    btst #TextEffect::THICK,[TextEffects + 1]
    beq AddSkew
    btst #FontFlag::IS_MONOSPACED,[FontHeader::FLAGS + 1,a4]
    bne AddSkew
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::THICK_PIXELS,a4],d0
    mulu [Frame::COUNT,a6],d0
    add.w d0,[TextLength]
    AddSkew:
    btst #TextEffect::SKEWED,[TextEffects + 1]
    beq GetLines
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::SKEW_LEFT,a4],d0
    add.w [FontHeader::SKEW_RIGHT,a4],d0
    add.w d0,[TextLength]
    GetLines:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::TOP,a4],d0
    add.w [FontHeader::BOTTOM,a4],d0
    addq.w #1,d0
    move.w d0,[TextLines]
    btst #TextEffect::OUTLINED,[TextEffects + 1]
    beq TellCorners
    move.w [Frame::COUNT,a6],d0
    asl.w #1,d0
    add.w d0,[TextLength]
    addq.w #2,[TextLines]
    TellCorners:
    movea.l [CallControl],a0
    move.w #4,[ControlArray::OUTPUT_POINTS,a0]
    movea.l [PointOutput],a5
    move.w [TextAngle],d0
    bra.w GoToAngle
    AtRight:
    clr.w [a5]+
    clr.w [a5]+
    move.w [TextLength],[a5]+
    clr.w [a5]+
    move.w [TextLength],[a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]
    bra.w Return
    AtTop:
    move.w [TextLines],[a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]+
    move.w [TextLength],[a5]+
    clr.w [a5]+
    move.w [TextLength],[a5]+
    clr.w [a5]+
    clr.w [a5]
    bra Return
    AtLeft:
    move.w [TextLength],[a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    clr.w [a5]+
    move.w [TextLength],[a5]+
    clr.w [a5]
    bra Return
    AtBottom:
    .if TOS_VERSION < $104
    ; A fault: the first corner has the lines' height in place of the text's length, and the last one has the two the
    ; other way round.
    clr.w [a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    move.w [TextLength],[a5]+
    move.w [TextLines],[a5]
    .else
    clr.w [a5]+
    move.w [TextLength],[a5]+
    clr.w [a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]+
    clr.w [a5]+
    move.w [TextLines],[a5]+
    move.w [TextLength],[a5]
    .endif
    bra Return
    .if TOS_VERSION < $104
    bra Return
    .endif
    GoToAngle:
    tst.w d0
    beq.w AtRight
    cmp.w #ANGLE_90,d0
    beq AtTop
    cmp.w #ANGLE_180,d0
    beq AtLeft
    cmp.w #ANGLE_270,d0
    beq AtBottom
    Return:
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 117, `vqt_width`: tells the width of a character's cell, and how far it moves to the left and to
;; the right. A character that the font hasn't got is answered with -1.
.proc GetCharacterWidth
    ; D7: the character.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [CurrentFont],a4
    movea.l [PointOutput],a5
    clr.w [4,a5]
    clr.w [8,a5]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w [FontHeader::FIRST,a4],d7
    bcs NotThere
    cmp.w [FontHeader::LAST,a4],d7
    bls GetWidth
    NotThere:
    movea.l [IntegerOutput],a0
    move.w #$FFFF,[a0]
    bra.w Return
    GetWidth:
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    sub.w [FontHeader::FIRST,a4],d7
    movea.l [FontHeader::PLACES,a4],a0
    movea.w d7,a1
    addq.w #1,a1
    adda.l a1,a1
    clr.w d0
    move.w [0,a0,a1.l],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l [FontHeader::PLACES,a4],a1
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [a1],d1
    sub.w d1,d0
    move.w d0,[a5]
    tst.w [Scales]
    beq TestOffsets
    cmpi.w #$FFFF,[ScaleStep]
    bne Scale
    asl [a5]
    bra TestOffsets
    Scale:
    move.w [a5],[a7]
    jsr [ScaleLength]
    move.w d0,[a5]
    TestOffsets:
    btst #FontFlag::HAS_OFFSETS,[FontHeader::FLAGS + 1,a4]
    beq Return
    movea.l [FontHeader::OFFSETS,a4],a0
    movea.w d7,a1
    adda.w a1,a1
    move.b [0,a0,a1.w],d0
    ext.w d0
    move.w d0,[4,a5]
    movea.l [FontHeader::OFFSETS,a4],a0
    movea.w d7,a1
    adda.w a1,a1
    move.b [1,a0,a1.w],d0
    ext.w d0
    move.w d0,[8,a5]
    Return:
    movea.l [CallControl],a5
    move.w #3,[ControlArray::OUTPUT_POINTS,a5]
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 130, `vqt_name`: tells the number of the typeface at a place in <FontLists>, from 1 on, and its
;; name, a word for each character. Past the last one it is the VDI's own.
.proc GetTypefaceName
    .enum Frame
        LOCALS = -6
        NEXT_LIST = -6
        FACE = -2
    .endenum
    ; D6: the asked. D7: the place.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [IntegerInput],a0
    move.w [a0],d6
    move.l #FontLists,[Frame::NEXT_LIST,a6]
    clr.w d7
    move.w #$FFFF,[Frame::FACE,a6]
    bra NextList
    TestFace:
    move.w [a3],d0
    cmp.w [Frame::FACE,a6],d0
    beq NextFont
    move.w [a3],[Frame::FACE,a6]
    addq.w #1,d7
    move.w d7,d0
    cmp.w d0,d6
    beq HasFace
    NextFont:
    movea.l [FontHeader::NEXT,a3],a3
    move.l a3,d0
    bne TestFace
    NextList:
    movea.l [Frame::NEXT_LIST,a6],a0
    movea.l [a0],a3
    move.l a3,d0
    addq.l #4,[Frame::NEXT_LIST,a6]
    tst.l d0
    bne TestFace
    movea.l #Font6x6,a3
    HasFace:
    movea.l [IntegerOutput],a4
    move.w [a3],[a4]+
    moveq #1,d7
    lea [FontHeader::NAME,a3],a5
    bra CopyCharacter
    NextCharacter:
    addq.w #1,d7
    CopyCharacter:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a4]+
    bne NextCharacter
    bra TestEnd
    AddZero:
    clr.w [a4]+
    addq.w #1,d7
    TestEnd:
    cmp.w #33,d7
    blt AddZero
    movea.l [CallControl],a0
    move.w #33,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 131, `vqt_fontinfo`: tells the font's first and last character, the widest cell, the distances of
;; the lines from the base line, and what the effects add.
.proc GetFontDistances
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [CurrentFont],a4
    movea.l [IntegerOutput],a5
    move.w [FontHeader::FIRST,a4],[a5]+
    move.w [FontHeader::LAST,a4],[a5]
    movea.l [PointOutput],a5
    move.w [FontHeader::WIDEST_CELL,a4],[a5]+
    move.w [FontHeader::BOTTOM,a4],[a5]+
    btst #TextEffect::THICK,[TextEffects + 1]
    beq NotThick
    move.w [FontHeader::THICK_PIXELS,a4],[a5]+
    bra TellSkew
    NotThick:
    clr.w [a5]+
    TellSkew:
    move.w [FontHeader::DESCENT,a4],[a5]+
    btst #TextEffect::SKEWED,[TextEffects + 1]
    beq NotSkewed
    move.w [FontHeader::SKEW_LEFT,a4],[a5]+
    move.w [FontHeader::HALF,a4],[a5]+
    move.w [FontHeader::SKEW_RIGHT,a4],[a5]+
    bra TellRest
    NotSkewed:
    clr.w [a5]+
    move.w [FontHeader::HALF,a4],[a5]+
    clr.w [a5]+
    TellRest:
    move.w [FontHeader::ASCENT,a4],[a5]+
    clr.w [a5]+
    move.w [FontHeader::TOP,a4],[a5]
    movea.l [CallControl],a5
    move.w #5,[ControlArray::OUTPUT_POINTS,a5]
    move.w #2,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; `v_justified`: draws a text that is as long as asked for. The words say whether the blanks and whether the characters
;; may be made wider or narrower, and the text follows them.
.proc DrawJustified
    .enum Frame
        LOCALS = -$26
        LENGTH = -$26
        EXTENT = -$24
        KEPT_ANSWERS = -$14
        KEPT_WORDS = -$10
        COUNT = -$C
        FITS_CHARACTERS = -$A
        FITS_BLANKS = -8
        KEPT_COUNT = -6
        LIMIT = -4
        BLANKS = -2
    .endenum
    ; D4: the letter step. D5: the blank step. D6: the rest step. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    movea.l [CallControl],a5
    addq.l #ControlArray::INPUT_WORDS,a5
    move.w [a5],d0
    move.w d0,[Frame::KEPT_COUNT,a6]
    subq.w #2,d0
    move.w d0,[a5]
    move.w d0,[Frame::COUNT,a6]

    ; <DrawTextCall> and <GetTextExtent> get the text without the two words.
    movea.l [IntegerInput],a5
    move.w [a5]+,[Frame::FITS_BLANKS,a6]
    move.w [a5]+,[Frame::FITS_CHARACTERS,a6]
    move.l [IntegerInput],[Frame::KEPT_WORDS,a6]
    move.l a5,[IntegerInput]
    move.l [PointOutput],[Frame::KEPT_ANSWERS,a6]
    lea [Frame::EXTENT,a6],a0
    move.l a0,[PointOutput]
    clr.w d7
    clr.w [Frame::BLANKS,a6]
    bra TestEnd
    NextCharacter:
    cmpi.w #32,[a5]+
    bne CountCharacter
    addq.w #1,[Frame::BLANKS,a6]
    CountCharacter:
    addq.w #1,d7
    TestEnd:
    cmp.w [Frame::COUNT,a6],d7
    blt NextCharacter
    bsr.w GetTextExtent
    movea.l [CallControl],a0
    clr.w [ControlArray::OUTPUT_POINTS,a0]
    movea.l [PointInput],a0
    move.w [4,a0],[Frame::LENGTH,a6]

    ; What is missing is shared by the blanks. The rest goes to the first ones, a pixel each.
    tst.w [Frame::FITS_BLANKS,a6]
    beq.w KeepBlanks
    tst.w [Frame::BLANKS,a6]
    beq.w KeepBlanks
    move.w [Frame::LENGTH,a6],d5
    sub.w [TextLength],d5
    ext.l d5
    divs [Frame::BLANKS,a6],d5
    move.w [Frame::LENGTH,a6],d0
    sub.w [TextLength],d0
    ext.l d0
    divs [Frame::BLANKS,a6],d0
    swap d0
    move.w d0,[SpaceRest]
    tst.w [SpaceRest]
    bge RestIsAdded
    moveq #-1,d6
    move.w [SpaceRest],d0
    neg.w d0
    move.w d0,[SpaceRest]
    bra TestLimit
    RestIsAdded:
    moveq #1,d6

    ; When the characters can take a part, a blank changes by no more than half of the widest cell.
    TestLimit:
    tst.w [Frame::FITS_CHARACTERS,a6]
    beq SplitBlankStep
    movea.l [CurrentFont],a0
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::WIDEST_CELL,a0],d0
    lsr.w #1,d0
    move.w d0,[Frame::LIMIT,a6]
    cmp.w [Frame::LIMIT,a6],d5
    ble TestLowest
    move.w [Frame::LIMIT,a6],d5
    clr.w [SpaceRest]
    TestLowest:
    move.w [Frame::LIMIT,a6],d0
    neg.w d0
    cmp.w d0,d5
    bge AddToLength
    move.w [Frame::LIMIT,a6],d0
    neg.w d0
    move.w d0,d5
    clr.w [SpaceRest]
    AddToLength:
    move.w d5,d0
    muls [Frame::BLANKS,a6],d0
    move.w d6,d1
    muls [SpaceRest],d1
    add.w d1,d0
    add.w d0,[TextLength]

    ; The steps across and down for the text's angle.
    SplitBlankStep:
    move.w [TextAngle],d0
    bra.w GoToBlankAngle
    BlanksAtRight:
    move.w d5,[SpaceX]
    clr.w [SpaceY]
    move.w d6,[SpaceRestX]
    clr.w [SpaceRestY]
    bra.w BlanksDone
    BlanksAtTop:
    clr.w [SpaceX]
    move.w d5,d0
    neg.w d0
    move.w d0,[SpaceY]
    clr.w [SpaceRestX]
    move.w d6,d0
    neg.w d0
    move.w d0,[SpaceRestY]
    bra BlanksDone
    BlanksAtLeft:
    move.w d5,d0
    neg.w d0
    move.w d0,[SpaceX]
    clr.w [SpaceY]
    move.w d6,d0
    neg.w d0
    move.w d0,[SpaceRestX]
    clr.w [SpaceRestY]
    bra BlanksDone
    BlanksAtBottom:
    clr.w [SpaceX]
    move.w d5,[SpaceY]
    clr.w [SpaceRestX]
    move.w d6,[SpaceRestY]
    bra BlanksDone
    bra BlanksDone
    GoToBlankAngle:
    tst.w d0
    beq BlanksAtRight
    cmp.w #ANGLE_90,d0
    beq BlanksAtTop
    cmp.w #ANGLE_180,d0
    beq BlanksAtLeft
    cmp.w #ANGLE_270,d0
    beq BlanksAtBottom
    BlanksDone:
    bra FitCharacters
    KeepBlanks:
    clr.w [SpaceX]
    clr.w [SpaceY]
    clr.w [SpaceRest]

    ; What is still missing is shared by all characters but the last in the same way.
    FitCharacters:
    tst.w [Frame::FITS_CHARACTERS,a6]
    beq.w KeepLetters
    cmpi.w #1,[Frame::COUNT,a6]
    ble.w KeepLetters
    move.w [Frame::LENGTH,a6],d4
    sub.w [TextLength],d4
    move.w [Frame::COUNT,a6],-[a7]
    subq.w #1,[a7]
    move.w d4,d0
    ext.l d0
    divs [a7]+,d0
    move.w d0,d4
    move.w [Frame::LENGTH,a6],d0
    sub.w [TextLength],d0
    ext.l d0
    move.w [Frame::COUNT,a6],d1
    subq.w #1,d1
    divs d1,d0
    swap d0
    move.w d0,[LetterRest]
    tst.w [LetterRest]
    bge RestIsAddedToo
    moveq #-1,d6
    move.w [LetterRest],d0
    neg.w d0
    move.w d0,[LetterRest]
    bra SplitLetterStep
    RestIsAddedToo:
    moveq #1,d6
    SplitLetterStep:
    move.w [TextAngle],d0
    bra.w GoToLetterAngle
    LettersAtRight:
    move.w d4,[LetterX]
    clr.w [LetterY]
    move.w d6,[LetterRestX]
    clr.w [LetterRestY]
    bra.w LettersDone
    LettersAtTop:
    clr.w [LetterX]
    move.w d4,d0
    neg.w d0
    move.w d0,[LetterY]
    clr.w [LetterRestX]
    move.w d6,d0
    neg.w d0
    move.w d0,[LetterRestY]
    bra LettersDone
    LettersAtLeft:
    move.w d4,d0
    neg.w d0
    move.w d0,[LetterX]
    clr.w [LetterY]
    move.w d6,d0
    neg.w d0
    move.w d0,[LetterRestX]
    clr.w [LetterRestY]
    bra LettersDone
    LettersAtBottom:
    clr.w [LetterX]
    move.w d4,[LetterY]
    clr.w [LetterRestX]
    move.w d6,[LetterRestY]
    bra LettersDone
    bra LettersDone
    GoToLetterAngle:
    tst.w d0
    beq LettersAtRight
    cmp.w #ANGLE_90,d0
    beq LettersAtTop
    cmp.w #ANGLE_180,d0
    beq LettersAtLeft
    cmp.w #ANGLE_270,d0
    beq LettersAtBottom
    LettersDone:
    bra Draw
    KeepLetters:
    clr.w [LetterX]
    clr.w [LetterY]
    clr.w [LetterRest]
    Draw:
    move.w [Frame::LENGTH,a6],[TextLength]
    bsr.w DrawTextCall
    movea.l [CallControl],a0
    move.w [Frame::KEPT_COUNT,a6],[ControlArray::OUTPUT_POINTS,a0]
    move.l [Frame::KEPT_ANSWERS,a6],[PointOutput]
    move.l [Frame::KEPT_WORDS,a6],[IntegerInput]
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 119, `vst_load_fonts`: takes the fonts that GDOS or the program has loaded, with the room for
;; effects that they need, and answers with the number of typefaces. The workstation keeps the first ones that it gets:
;; another call does nothing, and answers 0.
.proc LoadFonts
    ; D6: the faces. D7: the face.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a3
    movea.l [CallControl],a5
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    tst.l [Workstation::LOADED_FONTS,a3]
    beq Take
    movea.l [IntegerOutput],a0
    clr.w [a0]
    bra Return
    Take:
    move.w [ControlArray::SECOND,a5],[Workstation::EFFECT_BUFFER_2,a3]
    move.l [ControlArray::FIRST,a5],[Workstation::EFFECT_BUFFER,a3]
    movea.l [ControlArray::FONTS,a5],a4
    move.l a4,[Workstation::LOADED_FONTS,a3]
    moveq #-1,d7
    clr.w d6
    NextFont:
    cmp.w [a4],d7
    beq TestOrder
    move.w [a4],d7
    addq.w #1,d6

    ; The words of the font's picture come in the processor's order.
    TestOrder:
    btst #FontFlag::IS_MOTOROLA,[FontHeader::FLAGS + 1,a4]
    bne GoOn
    move.l [FontHeader::DATA,a4],[FontData]
    move.w [FontHeader::LINE_BYTES,a4],[FontBytes]
    move.w [FontHeader::HEIGHT,a4],[TextHeight]
    jsr [SwapFontBytes]
    eori.w #1 << FontFlag::IS_MOTOROLA,[FontHeader::FLAGS,a4]
    GoOn:
    movea.l [FontHeader::NEXT,a4],a4
    move.l a4,d0
    bne NextFont
    add.w d6,[Workstation::FONT_COUNT,a3]
    movea.l [IntegerOutput],a0
    move.w d6,[a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 120, `vst_unload_fonts`: forgets the fonts that were loaded, and goes back to the VDI's own room
;; for effects.
.proc UnloadFonts
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [CurrentWorkstation],a5
    clr.l [Workstation::LOADED_FONTS,a5]
    move.w [SecondTextRoom],[Workstation::EFFECT_BUFFER_2,a5]
    move.l #TextRoom,[Workstation::EFFECT_BUFFER,a5]
    move.w [FontCount],[Workstation::FONT_COUNT,a5]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; How far the second buffer is from the start of <TextRoom>, in bytes.
SecondTextRoom:
    .dbyt 204

;; <ScaleStep> for a change of size, and <ScalesUp>. For a larger size it is what is added as a fraction of the size
;; from which it is made, and for a smaller one the new size as such a fraction, in 65536ths.
;; In: a7 = the stack, with the return address, the size that there is and the size that is wanted, words
;; Out: d0 = the step, or <DOUBLE_SIZE> for twice the size or more; ScalesUp = whether text is made larger
.proc GetScaleStep
    .enum Frame
        FROM = 4
        TO = 6
    .endenum
    move.w [Frame::TO,a7],d0
    move.w [Frame::FROM,a7],d1
    cmp.w d1,d0
    ble Smaller
    move.w #1,[ScalesUp]
    sub.w d1,d0
    cmp.w d1,d0
    blt Divide
    moveq #-1,d0
    rts
    Smaller:
    clr.w [ScalesUp]
    tst.w d0
    bne Divide
    moveq #1,d0
    Divide:
    swap d0
    clr.w d0
    divu d1,d0
    rts
.endproc

;; Scales a length by <ScaleStep>. It becomes at least 1, unless it is 0.
;; In: a7 = the stack, with the return address and the length, a word
;; Out: d0 = the length
.proc ScaleLength
    move.w [4,a7],d1
    movem.l d2-d3,-[a7]
    move.w #$7FFF,d2
    move.w [ScaleStep],d3
    cmp.w #$FFFF,d3
    beq Skip2
    moveq #0,d0
    subq.w #1,d1
    bmi Skip
    btst #0,[ScalesUp + 1]
    beq Next2
    Next:
    add.w d3,d2
    bcc Count
    addq.w #1,d0
    Count:
    addq.w #1,d0
    dbf d1,Next
    Skip:
    bra Return
    Skip2:
    move.w d1,d0
    .if TOS_VERSION < $102
    lsl.w #1,d0
    .else
    add.w d0,d0
    .endif
    bra Return
    Next2:
    add.w d3,d2
    bcc Count2
    addq.w #1,d0
    Count2:
    dbf d1,Next2
    tst.w d0
    bne Return
    addq.w #1,d0
    Return:
    movem.l [a7]+,d2-d3
    rts
.endproc
