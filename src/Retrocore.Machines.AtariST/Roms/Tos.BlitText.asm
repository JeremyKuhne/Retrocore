; retrocore: style=strict
;; TOS: THE VDI'S CHARACTERS WITH THE BLITTER
;;
;; Draws a character with all of its effects, with the blitter's help. What the blitter can do on its way to the screen,
;; the colors, the light pattern and the slant, is done there. The rest is made in the two halves of <EffectBuffer>, one
;; after the other, where the character is one plane: scaling, thick and outlined text, and turning. Tos.asm describes
;; the system as a whole.

;; Draws a character, the one at <SourceX> and <SourceY> in the font's picture. The line-A routine 8 is this one too.
;; In: SourceX and the variables after it, WriteMode, Clips and the four after it, ScreenPlanes = the character, how to
;;   draw it, and where; ScaleSum = $8000 before the first character of scaled text
;; Out: TextX, TextY = the next character's place; ScaleSum = the next character's
;; Uses: d0-d7, a0-a4
.proc DrawCharacter
    movem.l a5-a6,-[a7]
    lea [ScreenPlanes],a6
    movea.l [DrawTextRoutine],a4
    jmp [a4]
.endproc

;; <DrawCharacter> with the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
.proc BlitText
    ; A5: <BlitterControl>. A6: <ScreenPlanes>. D5: the width that is needed. D6: the height.
    link a4,#TextJob::THICKNESS
    lea [BlitterControl & BUS_LINES],a5
    clr.w [TextJob::BUFFER,a4]
    movem.w [TextWidth - ScreenPlanes,a6],d5-d6
    tst.w [Scales - ScreenPlanes,a6]
    beq AddEffects
    move.w d6,-[a7]
    bsr.w ScaleLength
    addq.l #2,a7
    move.w d0,d6

    ; The width after scaling is what the fractions of all of its pixels add up to, and the pixels themselves when it
    ; gets larger.
    move.w [ScaleSum - ScreenPlanes,a6],d1
    move.w [ScaleStep - ScreenPlanes,a6],d2
    moveq #0,d3
    move.w d5,d0
    bra CountPixel
    Widen:
    add.w d2,d1
    bcc CountPixel
    addq.w #1,d3
    CountPixel:
    dbf d0,Widen
    btst #0,[ScalesUp + 1 - ScreenPlanes,a6]
    beq KeepScaledSize
    add.w d5,d3
    KeepScaledSize:
    move.w d1,[TextJob::NEXT_SCALE_SUM,a4]
    move.w d3,d5
    move.w d6,[TextJob::SCALED_HEIGHT,a4]
    move.w d5,[TextJob::SCALED_WIDTH,a4]
    beq.w BlitUncut::Advance

    ; What the effects need. D1 is the slant's part. In a font whose characters are all equally wide, thick text gets no
    ; wider, unless it is outlined or turned. A character with no width left goes on before <TextJob::THICKNESS> is set,
    ; so that the next one's place is wrong by what the stack had, unless the text is outlined.
    AddEffects:
    move.w [TextEffects - ScreenPlanes,a6],d0
    moveq #0,d1
    btst #TextEffect::SKEWED,d0
    beq GetPlace
    move.w [SkewRight - ScreenPlanes,a6],d1
    add.w [SkewLeft - ScreenPlanes,a6],d1
    GetPlace:
    movem.w [TextX - ScreenPlanes,a6],d2-d3
    movem.w d2-d3,[TextJob::SCREEN_X,a4]
    clr.w [TextJob::THICKNESS,a4]
    andi.w #1 << TextEffect::THICK | 1 << TextEffect::SKEWED | 1 << TextEffect::OUTLINED,d0
    beq TurnPlace
    btst #TextEffect::THICK,d0
    beq AddSkew
    tst.w [IsMonospaced - ScreenPlanes,a6]
    beq AddThickness
    btst #TextEffect::OUTLINED,d0
    bne AddThickness
    tst.w [TextAngle - ScreenPlanes,a6]
    beq AddSkew
    AddThickness:
    move.w [ThickPixels - ScreenPlanes,a6],d4
    move.w d4,[TextJob::THICKNESS,a4]
    add.w d4,d5
    AddSkew:
    add.w d1,d5
    btst #TextEffect::OUTLINED,d0
    beq TurnPlace
    addq.w #2,d5
    addq.w #2,d6

    ; The left upper corner of turned text: at 90 degrees the text goes up from its place, and at 180 degrees to the
    ; left. At 90 and 270 degrees the width and the height change places.
    TurnPlace:
    move.w [TextAngle - ScreenPlanes,a6],d0
    beq Clip
    cmpi.w #ANGLE_90,d0
    bne Test180
    sub.w d5,d3
    move.w d3,[TextJob::SCREEN_Y,a4]
    bra SwapSize
    Test180:
    cmpi.w #ANGLE_180,d0
    bne Test270
    sub.w d5,d2
    move.w d2,[TextJob::SCREEN_X,a4]
    bra Clip
    Test270:
    cmpi.w #ANGLE_270,d0
    bne Clip
    SwapSize:
    exg d5,d6

    ; What is cut off at each side. D0 gets -1 as soon as something is. A character that is outside as a whole isn't
    ; drawn.
    Clip:
    moveq #0,d0
    move.l d0,[TextJob::CUT_LINES,a4]
    move.l d0,[TextJob::CUT_TOP,a4]
    tst.w [Clips - ScreenPlanes,a6]
    beq GetSource
    move.w [ClipTop - ScreenPlanes,a6],d4
    cmp.w d4,d3
    bge ClipLower
    move.w d4,d0
    sub.w d3,d0
    move.w d0,[TextJob::CUT_TOP,a4]
    add.w d0,[TextJob::CUT_LINES,a4]
    add.w d6,d3
    moveq #-1,d0
    cmp.w d4,d3
    ble.w BlitUncut::Advance
    sub.w d6,d3
    ClipLower:
    move.w [ClipBottom - ScreenPlanes,a6],d4
    cmp.w d4,d3
    bgt.w BlitUncut::Advance
    add.w d6,d3
    subq.w #1,d3
    sub.w d4,d3
    ble ClipAtLeft
    add.w d3,[TextJob::CUT_LINES,a4]
    moveq #-1,d0
    ClipAtLeft:
    move.w [ClipLeft - ScreenPlanes,a6],d4
    cmp.w d4,d2
    bge ClipAtRight
    move.w d4,d0
    sub.w d2,d0
    move.w d0,[TextJob::CUT_LEFT,a4]
    add.w d0,[TextJob::CUT_COLUMNS,a4]
    add.w d5,d2
    moveq #-1,d0
    cmp.w d4,d2
    ble.w BlitUncut::Advance
    sub.w d5,d2
    ClipAtRight:
    move.w [ClipRight - ScreenPlanes,a6],d4
    cmp.w d4,d2
    bgt.w BlitUncut::Advance
    add.w d5,d2
    subq.w #1,d2
    cmp.w d4,d2
    ble GetSource
    sub.w d4,d2
    add.w d2,[TextJob::CUT_COLUMNS,a4]
    moveq #-1,d0

    ; A0 gets the word with the start of the character's last line: the blitter goes from the last line up, which
    ; slanted text needs. D0 is the character's first column in the picture, D4 its last, D3 their difference and D7 the
    ; number of lines less 1. The high word of D0 stays, and tells whether something is cut off.
    GetSource:
    move.w d0,[TextJob::IS_CUT,a4]
    move.w [FontBytes - ScreenPlanes,a6],[TextJob::SOURCE_BYTES,a4]
    move.w [TextHeight - ScreenPlanes,a6],[TextJob::LINES,a4]
    clr.w [TextJob::LIGHT_MASK,a4]
    clr.w [TextJob::SKEW_MASK,a4]
    move.w [SourceX - ScreenPlanes,a6],d0
    move.w [TextWidth - ScreenPlanes,a6],d3
    subq.w #1,d3
    bmi.w BlitUncut::Advance
    move.w d0,d4
    add.w d3,d4
    move.w d0,d2
    lsr.w #4,d2
    add.w d2,d2
    move.w [SourceY - ScreenPlanes,a6],d5
    move.w [TextHeight - ScreenPlanes,a6],d7
    subq.w #1,d7
    bmi.w BlitUncut::Advance
    add.w d7,d5
    mulu [FontBytes - ScreenPlanes,a6],d5
    movea.l d5,a0
    adda.l [FontData - ScreenPlanes,a6],a0
    adda.w d2,a0

    ; Scaling, from the first line on, into the first buffer. The high word of D1 keeps the slant's pixels. Its low word
    ; is the bytes for a line, enough for twice the character's width.
    tst.w [Scales - ScreenPlanes,a6]
    beq.w StartEffects
    swap d1
    move.w d7,d5
    mulu [FontBytes - ScreenPlanes,a6],d7
    suba.l d7,a0
    move.w d0,d2
    andi.w #LAST_PIXEL,d2
    move.w d3,d1
    addq.w #1,d1
    movea.l [EffectBuffer - ScreenPlanes,a6],a1
    move.w [EffectBuffer2 - ScreenPlanes,a6],[TextJob::BUFFER,a4]
    move.w #FIRST_PIXEL,d3
    move.w d3,d4
    lsr.w d2,d3
    lsr.w #3,d1
    add.w d1,d1
    addq.w #2,d1
    move.w d1,[TextJob::TARGET_BYTES,a4]
    move.w d1,[TextJob::SOURCE_BYTES,a4]
    movea.l a1,a3
    move.w [ScalesUp - ScreenPlanes,a6],d7
    roxr.l #1,d7 ; <ScalesUp>, as bit 31
    moveq #0,d7
    roxr.l #1,d7
    move.w [FontBytes - ScreenPlanes,a6],d7
    move.w [ScaleStep - ScreenPlanes,a6],d2
    move.w #FIRST_PIXEL - 1,d6

    ; To make the character smaller, a line is only taken when its fraction carries. To make it larger, each line is
    ; taken once, and once more when it carries.
    tst.l d7
    bmi MakeLarger
    MakeSmaller:
    add.w d2,d6
    bcc StepSource
    bsr.w ScaleRow
    StepSource:
    adda.w d7,a0
    dbf d5,MakeSmaller
    bra HasScaled
    MakeLarger:
    add.w d2,d6
    bcc ScaleOnce
    bsr.w ScaleRow
    ScaleOnce:
    bsr.w ScaleRow
    adda.w d7,a0
    dbf d5,MakeLarger

    ; The scaled character is the source from here on.
    HasScaled:
    move.w [TextJob::NEXT_SCALE_SUM,a4],[ScaleSum - ScreenPlanes,a6]
    movea.l [EffectBuffer - ScreenPlanes,a6],a0
    move.w [TextJob::SCALED_HEIGHT,a4],d7
    move.w d7,[TextJob::LINES,a4]
    subq.w #1,d7
    clr.w d0
    move.w [TextJob::SCALED_WIDTH,a4],d3
    subq.w #1,d3
    move.w d3,d4
    move.w d7,d2
    mulu [TextJob::SOURCE_BYTES,a4],d2
    adda.l d2,a0
    swap d1

    ; The effects that need a buffer. Slanting is left to the blitter's last run, unless the character is cut off or
    ; outlined or turned. What they add to the width is in D5.
    StartEffects:
    moveq #16,d6
    moveq #0,d5
    move.w #BLITTER_SOURCE << 8,[BlitterInput - BlitterControl,a5]
    move.w #$FFFF,[BlitterMiddleMask - BlitterControl,a5]
    move.w [TextEffects - ScreenPlanes,a6],d2
    andi.w #1 << TextEffect::THICK | 1 << TextEffect::SKEWED | 1 << TextEffect::OUTLINED,d2
    beq.w Turn
    tst.w [TextAngle - ScreenPlanes,a6]
    bne TestSkewed
    cmpi.w #1 << TextEffect::SKEWED,d2
    bne TestThickAndSkewed
    tst.l d0
    bpl.w BlitToScreen
    bra SkewNow
    TestThickAndSkewed:
    cmpi.w #1 << TextEffect::THICK | 1 << TextEffect::SKEWED,d2
    bne TestSkewed
    tst.l d0
    bpl AddRoom
    bra SkewNow
    TestSkewed:
    btst #TextEffect::SKEWED,d2
    beq AddRoom
    SkewNow:
    move.w #SkewNarrow - SkewNarrow,[TextJob::SKEW_ROUTINE,a4]
    move.w [SkewMask - ScreenPlanes,a6],[TextJob::SKEW_MASK,a4]
    not.w [TextJob::SKEW_MASK,a4]
    add.w d1,d5
    AddRoom:
    add.w [TextJob::THICKNESS,a4],d5
    btst #TextEffect::OUTLINED,d2
    beq NoOutline
    addq.w #2,d5
    addq.w #1,d6
    moveq #1,d2
    bra GetBuffer
    NoOutline:
    moveq #0,d2

    ; The second buffer is cleared, as one plane: the character's lines, and for outlined text two lines above it and
    ; one below. A1 is the character's last line there, and A2 its first.
    GetBuffer:
    add.w d3,d6
    add.w d5,d6
    lsr.w #4,d6
    add.w d6,d6
    move.w d6,[TextJob::TARGET_BYTES,a4]
    move.w d6,d1
    mulu d7,d6
    movea.l [EffectBuffer - ScreenPlanes,a6],a1
    adda.w [EffectBuffer2 - ScreenPlanes,a6],a1
    clr.w [TextJob::BUFFER,a4]
    movea.l a1,a2
    movea.l a1,a3
    adda.l d6,a1
    tst.w d2
    beq CountWords
    add.w d1,d1
    add.w d1,d6
    adda.w d1,a2
    adda.w d1,a1
    CountWords:
    add.w d1,d6
    lsr.w #1,d6
    moveq #0,d1
    bra CountClear
    ClearWord:
    move.w d1,[a3]+
    CountClear:
    dbf d6,ClearWord

    ; The character is copied there without a change of its colors, as one plane.
    move.w d3,d6
    add.w d2,d6
    add.w d5,d3
    move.w #2,[BlitterTargetStep - BlitterControl,a5]
    clr.w [TextJob::PLANES_BACK,a4]
    move.w #1,[TextJob::PLANES,a4]
    move.w #1,[TextJob::FRONT_COLOR,a4]
    clr.w [TextJob::BACK_COLOR,a4]
    move.w #LOGIC_MODES + LogicRules::COPY,[TextJob::MODE,a4]
    movem.l d2-d3/d7/a1,-[a7]
    move.w [TextJob::LINES,a4],-[a7]
    bsr.w BlitPicture
    move.w [a7]+,[TextJob::LINES,a4]
    btst #TextEffect::THICK,[TextEffects + 1 - ScreenPlanes,a6]
    beq HasThickened

    ; Thick text: each pixel is also drawn at the right of itself, as often as <ThickPixels> says. What leaves a word
    ; goes on into the next.
    move.w [TextJob::LINES,a4],d3
    move.w [ThickPixels - ScreenPlanes,a6],d1
    subq.w #1,d1
    tst.w [IsMonospaced - ScreenPlanes,a6]
    beq GetWords
    clr.w [TextJob::THICKNESS,a4]
    GetWords:
    move.w [TextJob::TARGET_BYTES,a4],d0
    lsr.w #1,d0
    subq.w #1,d0
    bra CountLine
    ThickenLine:
    moveq #0,d6
    move.w d0,d2
    ThickenWord:
    moveq #0,d4
    move.w [a2],d4
    swap d4
    move.l d4,d7
    move.w d1,d5
    AddPixel:
    lsr.l #1,d7
    or.l d7,d4
    dbf d5,AddPixel
    swap d4
    or.w d6,d4
    move.w d4,[a2]+
    swap d4
    move.w d4,d6
    dbf d2,ThickenWord
    CountLine:
    dbf d3,ThickenLine
    HasThickened:
    movem.l [a7]+,d0/d3/d7/a0
    move.w d3,d4
    move.w [TextJob::TARGET_BYTES,a4],[TextJob::SOURCE_BYTES,a4]
    tst.w d0
    beq.w Turn

    ; Outlined text: a pixel is set when it isn't set in the character, but one of its eight neighbors is. The outline
    ; replaces the character line by line, so the buffer's first line keeps what the line above was. The result has a
    ; line more at the top and at the bottom.
    movem.l d0/d3-d4/d7/a0,-[a7]
    movea.l [EffectBuffer - ScreenPlanes,a6],a0
    adda.w [EffectBuffer2 - ScreenPlanes,a6],a0
    move.w [TextJob::SOURCE_BYTES,a4],d7
    addq.w #2,[TextJob::LINES,a4]
    move.w [TextJob::LINES,a4],d6
    lea [0,a0,d7.w],a1
    lea [0,a1,d7.w],a2
    lsr.w #1,d7
    subq.w #1,d7
    bra.w CountOutline
    OutlineLine:
    movem.l d6-d7/a0-a2,-[a7]
    moveq #0,d5
    moveq #0,d6
    move.l [a2],d1
    lsr.l #1,d1
    OutlineWord:
    move.l [a0],d0
    move.b d5,d0
    ror.l #1,d0
    move.l [a1],d2
    move.b d6,d2
    move.l d2,d3
    ror.l #1,d3
    move.l d3,d4
    ror.l #1,d4
    move.l d0,d5
    move.l d0,d6
    eor.l d2,d0
    eor.l d3,d5
    eor.l d4,d6
    rol.l #1,d5
    rol.l #2,d6
    or.l d5,d0
    or.l d6,d0
    move.l d1,d5
    move.l d1,d6
    eor.l d2,d1
    eor.l d3,d5
    eor.l d4,d6
    rol.l #1,d5
    rol.l #2,d6
    or.l d1,d0
    or.l d5,d0
    or.l d6,d0
    eor.l d3,d2
    eor.l d3,d4
    rol.l #2,d4
    or.l d2,d0
    or.l d4,d0
    swap d0
    move.w [a1],d6
    move.w d6,d5
    eor.w d0,d5
    and.w d0,d5
    addq.l #2,a2
    move.l [a2],d1
    move.b [-1,a2],d1
    ror.l #1,d1
    move.w d5,[a1]+
    move.w [a0],d5
    move.w d6,[a0]+
    dbf d7,OutlineWord
    movem.l [a7]+,d6-d7/a0-a2
    movea.l a2,a1
    adda.w [TextJob::SOURCE_BYTES,a4],a2
    cmpi.w #1,d6
    bne CountOutline
    movea.l a1,a2
    CountOutline:
    dbf d6,OutlineLine
    movem.l [a7]+,d0/d3-d4/d7/a0
    clr.w d0
    adda.w [TextJob::SOURCE_BYTES,a4],a0
    addq.w #2,d7

    ; Turned text goes into the buffer that is free, whose distance from the first is in <TextJob::BUFFER>. The
    ; character's thickness, which the place was moved by, is taken back, but in a font of equal widths
    ; <TextJob::THICKNESS> is 0 by now, and the place stays moved.
    Turn:
    move.w [TextAngle - ScreenPlanes,a6],d5
    beq.w GoOn
    movea.l [EffectBuffer - ScreenPlanes,a6],a1
    adda.w [TextJob::BUFFER,a4],a1
    move.w [TextJob::THICKNESS,a4],d4
    move.w [TextJob::SOURCE_BYTES,a4],d6
    cmpi.w #ANGLE_180,d5
    beq.w TurnBack

    ; At 90 and 270 degrees the character's lines become columns. For 270 degrees its first column becomes the first
    ; line, read from the last line up, and for 90 degrees the last line, read from the first line down.
    move.w d7,d1
    add.w #16,d1
    lsr.w #4,d1
    add.w d1,d1
    move.w d1,[TextJob::SOURCE_BYTES,a4]
    movea.l a1,a2
    move.w d1,d2
    mulu d3,d2
    adda.l d2,a2
    movem.l d3/d7/a2,-[a7]
    cmpi.w #ANGLE_270,d5
    beq TurnLines
    add.w d4,[TextJob::SCREEN_Y,a4]
    move.w d7,d2
    mulu d6,d2
    suba.l d2,a0
    neg.w d6
    neg.w d1
    movea.l a2,a1

    ; D4 is the bit of the column in hand, and D2 that of the target.
    TurnLines:
    not.w d0
    andi.w #LAST_PIXEL,d0
    moveq #0,d4
    bset d0,d4
    moveq #0,d0
    TurnColumn:
    movem.l d7/a0-a1,-[a7]
    move.w #FIRST_PIXEL,d2
    TurnPixel:
    move.w [a0],d5
    and.w d4,d5
    beq StepTargetBit
    or.w d2,d0
    StepTargetBit:
    ror.w #1,d2
    bcc StepLine
    move.w d0,[a1]+
    moveq #0,d0
    suba.w d6,a0
    dbf d7,TurnPixel
    bra EndColumn
    StepLine:
    suba.w d6,a0
    dbf d7,TurnPixel
    move.w d0,[a1]
    moveq #0,d0
    EndColumn:
    movem.l [a7]+,d7/a0-a1
    adda.w d1,a1
    ror.w #1,d4
    bcc CountColumn
    addq.l #2,a0
    CountColumn:
    dbf d3,TurnColumn
    movem.l [a7]+,d3/d7/a0
    exg d3,d7
    addq.w #1,d7
    move.w d7,[TextJob::LINES,a4]
    subq.w #1,d7
    clr.w d0
    move.w d0,d4
    add.w d3,d4
    bra.w GoOn

    ; At 180 degrees the lines are read from the last up, each from its last word back, and the bits of each word are
    ; turned around.
    TurnBack:
    add.w d4,[TextJob::SCREEN_X,a4]
    move.w d0,d1
    andi.w #LAST_PIXEL,d1
    add.w d3,d1
    add.w #16,d1
    lsr.w #3,d1
    andi.w #$FFFE,d1
    move.w d1,[TextJob::SOURCE_BYTES,a4]
    adda.w d1,a0
    lsr.w #1,d1
    subq.w #1,d1
    move.w d7,-[a7]
    TurnBackLine:
    movea.l a0,a2
    move.w d1,d2
    TurnBackWord:
    move.w -[a2],d4
    moveq #0,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    lsr.w #1,d4
    roxl.w #1,d5
    move.w d5,[a1]+
    dbf d2,TurnBackWord
    suba.w d6,a0
    dbf d7,TurnBackLine
    move.w [a7]+,d7

    ; The last line is the source. Its first column is where the word's unused bits have come to.
    add.w d1,d1
    addq.w #2,d1
    suba.w d1,a1
    movea.l a1,a0
    add.w d3,d0
    addq.w #1,d0
    neg.w d0
    andi.w #LAST_PIXEL,d0
    move.w d0,d4
    add.w d3,d4
    GoOn:
    bra BlitToScreen
.endproc

;; For 1 to 4 planes: the bytes from a word on the screen to the next of the same plane. There is no screen with 3.
PlaneSteps:
    .byte $02, $04, 0, $08

;; The last run of <BlitText>, onto the screen.
;; In: a0 = the source's word with the start of the last line; a4 = <BlitText>'s frame, <TextJob>; a5 =
;;   <BlitterControl>; a6 = <ScreenPlanes>; d0 = the first column in the source; d3 = the width less 1; d4 = the last
;;   column; d7 = the lines less 1
.proc BlitToScreen
    move.w [WriteMode - ScreenPlanes,a6],[TextJob::MODE,a4]
    move.w [FormBytes - ScreenPlanes,a6],[TextJob::TARGET_BYTES,a4]
    move.w [0,a6],d1
    move.w d1,[TextJob::PLANES,a4]
    move.b [PlaneSteps - 1,pc,d1.w],d1
    move.w d1,[BlitterTargetStep - BlitterControl,a5]
    subq.w #2,d1
    move.w d1,[TextJob::PLANES_BACK,a4]
    move.w [TextFront - ScreenPlanes,a6],[TextJob::FRONT_COLOR,a4]
    move.w [TextBack - ScreenPlanes,a6],[TextJob::BACK_COLOR,a4]

    ; Light text: the blitter's halftone masks it.
    btst #TextEffect::LIGHT,[TextEffects + 1 - ScreenPlanes,a6]
    beq TestSkewed
    move.w [LightMask - ScreenPlanes,a6],d1
    not.w d1
    beq TestSkewed
    move.w d1,[TextJob::LIGHT_MASK,a4]
    move.b #BLITTER_SOURCE | BLITTER_HALFTONE,[BlitterInput - BlitterControl,a5]

    ; Slanted text, when a buffer hasn't had it slanted already.
    TestSkewed:
    btst #TextEffect::SKEWED,[TextEffects + 1 - ScreenPlanes,a6]
    beq TestCut
    tst.w [TextJob::SKEW_MASK,a4]
    beq SkewHere
    clr.w [TextJob::SKEW_MASK,a4]
    bra TestCut
    SkewHere:
    move.w #SkewNarrow - SkewNarrow,[TextJob::SKEW_ROUTINE,a4]
    move.w [SkewMask - ScreenPlanes,a6],d1
    not.w d1
    move.w d1,[TextJob::SKEW_MASK,a4]
    TestCut:
    tst.w [TextJob::IS_CUT,a4]
    beq BlitUncut

    ; Only the part of the character that isn't cut off. <SourceY> gets the lines that are cut off at the top added.
    sub.w [TextJob::CUT_COLUMNS,a4],d3
    sub.w [TextJob::CUT_LINES,a4],d7
    move.w [TextJob::CUT_LEFT,a4],d2
    move.w d0,d5
    add.w d2,d0
    move.w d0,d6
    move.w d0,d4
    add.w d3,d4
    lsr.w #4,d5
    lsr.w #4,d6
    sub.w d5,d6
    add.w d6,d6
    adda.w d6,a0
    move.w [TextJob::CUT_LINES,a4],d5
    sub.w [TextJob::CUT_TOP,a4],d5
    mulu [TextJob::SOURCE_BYTES,a4],d5
    suba.l d5,a0
    add.w [TextJob::SCREEN_X,a4],d2
    move.w d2,d6
    add.w d3,d6
    movea.l [_v_bas_ad],a1
    move.w d2,d5
    move.w [0,a6],d3
    move.b [TextColumnShifts - 1,pc,d3.w],d3
    andi.w #~LAST_PIXEL & $FFFF,d5
    asr.w d3,d5
    move.w [TextJob::CUT_TOP,a4],d3
    add.w d3,[SourceY - ScreenPlanes,a6]
    add.w [TextJob::SCREEN_Y,a4],d3
    add.w d7,d3
    muls [TextJob::TARGET_BYTES,a4],d3
    adda.l d3,a1
    adda.w d5,a1
    addq.w #1,d7
    move.w d7,[TextJob::LINES,a4]
    bra BlitUncut::Blit
.endproc

;; <ColumnShifts> again.
TextColumnShifts:
    .byte $03, $02, 0, $01, 0, 0, 0, 0

;; <BlitToScreen> for a character that nothing is cut off from. It takes what <BlitToScreen> does.
.proc BlitUncut
    move.w [TextJob::SCREEN_X,a4],d2
    move.w d2,d6
    add.w d3,d6
    movea.l [_v_bas_ad],a1
    move.w d2,d5
    move.w [0,a6],d3
    move.b [TextColumnShifts - 1,pc,d3.w],d3
    andi.w #~LAST_PIXEL & $FFFF,d5
    asr.w d3,d5
    move.w [TextJob::SCREEN_Y,a4],d3
    add.w d7,d3
    muls [TextJob::TARGET_BYTES,a4],d3
    adda.l d3,a1
    adda.w d5,a1
    Blit:
    bsr.w BlitPicture

    ; The next character's place. Outlined text moves by its width and 2 pixels, thick or not.
    Advance:
    move.w [TextWidth - ScreenPlanes,a6],d0
    tst.w [Scales - ScreenPlanes,a6]
    beq AddRoom
    move.w [TextJob::SCALED_WIDTH,a4],d0
    move.w [TextJob::NEXT_SCALE_SUM,a4],[ScaleSum - ScreenPlanes,a6]
    AddRoom:
    btst #TextEffect::OUTLINED,[TextEffects + 1 - ScreenPlanes,a6]
    beq AddThickness
    addq.w #2,d0
    bra MovePlace
    AddThickness:
    add.w [TextJob::THICKNESS,a4],d0
    MovePlace:
    move.w [TextAngle - ScreenPlanes,a6],d1
    bne Test90
    MoveRight:
    add.w d0,[TextX - ScreenPlanes,a6]
    Return:
    unlk a4
    movem.l [a7]+,a5-a6
    rts
    Test90:
    cmpi.w #ANGLE_90,d1
    bne Test180
    sub.w d0,[TextY - ScreenPlanes,a6]
    bra Return
    Test180:
    cmpi.w #ANGLE_180,d1
    bne Test270
    sub.w d0,[TextX - ScreenPlanes,a6]
    bra Return
    Test270:
    cmpi.w #ANGLE_270,d1
    bne MoveRight
    add.w d0,[TextY - ScreenPlanes,a6]
    bra Return
.endproc

;; For 0 to 16 pixels, a word with so many bits set, from the left.
FirstPixels:
    .dbyt 0, $8000, $C000, $E000, $F000, $F800, $FC00, $FE00
    .dbyt $FF00, $FF80, $FFC0, $FFE0, $FFF0, $FFF8, $FFFC, $FFFE
    .dbyt $FFFF

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, and slants it on the way.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a4 = <TextJob>, with the lines,
;;   distances and colors; a5 = <BlitterControl>; d0 = the source's first column; d4 = its last; d2 = the target's first
;;   column; d6 = its last
;; Uses: d0-d7, a0, a1
.proc BlitPicture
    ; D3: the last mask, and in the high word the first. D4: the source's words less 1. D5: not 0 when the source's last
    ; column is further left in its word than the first. D6: the target's words less 1. D7: how far the pixels move to
    ; the right, and then the control word.
    move.w #2,[BlitterSourceStep - BlitterControl,a5]
    moveq #15,d1
    move.w d2,d5
    and.w d1,d5
    move.w d5,d7
    add.w d5,d5
    move.w [FirstPixels,pc,d5.w],d3
    not.w d3
    swap d3
    move.w d6,d5
    and.w d1,d5
    add.w d5,d5
    move.w [FirstPixels + 2,pc,d5.w],d3
    move.w d0,d5
    and.w d1,d5
    sub.w d5,d7
    sub.w d4,d5
    neg.w d5
    eor.w d4,d5
    and.w #~LAST_PIXEL & $FFFF,d5
    asr.w #4,d0
    asr.w #4,d4
    asr.w #4,d2
    asr.w #4,d6
    move.w d4,d1
    sub.w d0,d4
    move.w d6,d1
    sub.w d2,d6

    ; One word a line at the target: both masks in one. When the source has only one word as well, the blitter doesn't
    ; use the step from a word to the next, but its sign still tells it to move the pixels to the left.
    bgt TestSkewed
    move.l d3,d5
    clr.w d5
    swap d5
    and.l d5,d3
    swap d3
    tst.w d4
    bne UseTwoWords
    move.w d6,d0
    addq.w #1,d0
    move.w d0,[BlitterColumns - BlitterControl,a5]
    move.w d7,[BlitterSourceStep - BlitterControl,a5]
    move.w [TextJob::SOURCE_BYTES,a4],d0
    neg.w d0
    move.w d0,[BlitterSourceSkip - BlitterControl,a5]
    move.w [TextJob::TARGET_BYTES,a4],d0
    neg.w d0
    move.w d0,[BlitterTargetSkip - BlitterControl,a5]
    and.w #LAST_PIXEL,d7
    ori.w #BLITTER_GO,d7
    bra SetMasks

    ; More than one word at the target: how to slant depends on the source.
    TestSkewed:
    tst.w [TextJob::SKEW_MASK,a4]
    beq GetControl
    tst.w d4
    beq GetControl
    move.w #SkewWide - SkewNarrow,d0
    tst.w d5
    beq SetSkewRoutine
    move.w #SkewWideOver - SkewNarrow,d0
    cmpi.w #1,d4
    bne SetSkewRoutine
    UseTwoWords:
    move.w #SkewTwoWords - SkewNarrow,d0
    SetSkewRoutine:
    move.w d0,[TextJob::SKEW_ROUTINE,a4]

    ; The control word: whether the source needs a word more at the start of a line, and whether it has one to read at
    ; the end.
    GetControl:
    moveq #0,d1
    move.w d6,d0
    addq.w #1,d0
    move.w d0,[BlitterColumns - BlitterControl,a5]
    tst.w d7
    bge TestSameWords
    addq.w #2,d1
    TestSameWords:
    cmp.w d4,d6
    bne GetSkips
    addq.w #4,d1
    GetSkips:
    move.w d4,d0
    muls [BlitterSourceStep - BlitterControl,a5],d4
    neg.w d4
    sub.w [TextJob::SOURCE_BYTES,a4],d4
    muls [BlitterTargetStep - BlitterControl,a5],d6
    neg.w d6
    sub.w [TextJob::TARGET_BYTES,a4],d6
    move.w d4,[BlitterSourceSkip - BlitterControl,a5]
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    and.w #LAST_PIXEL,d7
    or.w [TextControls,pc,d1.w],d7
    SetMasks:
    move.w d3,[BlitterLastMask - BlitterControl,a5]
    swap d3
    move.w d3,[BlitterFirstMask - BlitterControl,a5]

    ; The light pattern, the same on all lines but turned by a pixel with each.
    move.w [TextJob::LIGHT_MASK,a4],d6
    beq TestSkewMask
    not.w d6
    lea [BlitterHalftone - BlitterControl,a5],a5
    moveq #15,d0
    SetHalftone:
    move.w d6,[a5]+
    ror.w #1,d6
    dbf d0,SetHalftone
    lea [BlitterControl - BlitterHalftone - 32,a5],a5
    TestSkewMask:
    tst.w [TextJob::SKEW_MASK,a4]
    bne.w SkewText
    GetPlanes:
    move.w [TextJob::LINES,a4],d4
    move.w [TextJob::PLANES,a4],d5
    move.w [TextJob::BACK_COLOR,a4],d2
    move.w [TextJob::FRONT_COLOR,a4],d3
    bra BlitPlanes::Count
.endproc

;; The control word and skew for <BlitPicture>. The first two are for when the source and the target have different
;; numbers of words, and the second and fourth for pixels that move to the left.
TextControls:
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS | BLITTER_SKIPS_LAST, BLITTER_GO | BLITTER_KEEPS_BUS | BLITTER_READ_AHEAD
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS, BLITTER_GO | BLITTER_KEEPS_BUS | BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST

;; Copies lines to each of the planes, each time from the same source. It starts at `BlitPlanes::Count`.
;; In: a0 = the source; a1 = the target; a4 = <TextJob>; a5 = <BlitterControl>; d2 = the background's color; d3 = the
;;   text's color; d4 = the lines; d5 = the planes; d7 = the control word
;; Uses: d2, d3, d5, d6, a1
.proc BlitPlanes
    move.l a0,[BlitterSource - BlitterControl,a5]
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d4,[BlitterLines - BlitterControl,a5]

    ; The rule by the way to draw, and the plane's bits of the text's color and the background's.
    move.w [TextJob::MODE,a4],d6
    lsr.w #1,d3
    addx.w d6,d6
    lsr.w #1,d2
    addx.w d6,d6
    move.b [TextRules,pc,d6.w],[BlitterRule - BlitterControl,a5]
    move.w d7,[a5]
    addq.l #2,a1
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d6
    Wait:
    bset d6,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    Count:
    dbf d5,BlitPlanes
    rts
.endproc

;; The rules for text (<LogicRules>), four for each way to draw: for the plane's bits of the text's color and the
;; background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1. After the four of <WriteModes>, from <LOGIC_MODES> on, come the
;; 16 rules themselves.
TextRules:
    .byte LogicRules::CLEAR, LogicRules::CLEAR, LogicRules::COPY, LogicRules::COPY
    .byte LogicRules::ERASE, LogicRules::ERASE, LogicRules::OR, LogicRules::OR
    .byte LogicRules::XOR, LogicRules::XOR, LogicRules::XOR, LogicRules::XOR
    .byte LogicRules::AND, LogicRules::AND, LogicRules::OR_INVERTED, LogicRules::OR_INVERTED
    .byte LogicRules::CLEAR, LogicRules::SET, LogicRules::CLEAR, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::NAND, LogicRules::AND, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::OR_INVERTED, LogicRules::AND_INVERTED_TARGET, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::COPY_INVERTED, LogicRules::COPY, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::OR_INVERTED_TARGET, LogicRules::ERASE, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::INVERT, LogicRules::KEEP, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::EQUAL, LogicRules::XOR, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::NOR, LogicRules::OR, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::OR, LogicRules::NOR, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::XOR, LogicRules::EQUAL, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::KEEP, LogicRules::INVERT, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::ERASE, LogicRules::OR_INVERTED_TARGET, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::COPY, LogicRules::COPY_INVERTED, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::AND_INVERTED_TARGET, LogicRules::OR_INVERTED, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::AND, LogicRules::NAND, LogicRules::SET
    .byte LogicRules::CLEAR, LogicRules::CLEAR, LogicRules::SET, LogicRules::SET

    .byte "  Dave StaUgas loves Bea Hablig Nu"

;; Copies the character in groups of lines and moves each group by a pixel more to the right than the one below it. A
;; line ends a group when the bit for it in <TextJob::SKEW_MASK> is set.
;; In: a0 = the source; a1 = the target; a4 = <TextJob>; a5 = <BlitterControl>, set for the last line; d7 = the control
;;   word
;; Uses: d0-d7, a0, a1
.proc SkewText
    ; D0: the first mask, and in the low word the last.
    move.w [BlitterFirstMask - BlitterControl,a5],d0
    swap d0
    move.w [BlitterLastMask - BlitterControl,a5],d0
    NextGroup:
    move.w d0,[BlitterLastMask - BlitterControl,a5]
    swap d0
    move.w d0,[BlitterFirstMask - BlitterControl,a5]
    swap d0
    move.w [TextJob::PLANES,a4],d5
    move.w [TextJob::BACK_COLOR,a4],d2
    move.w [TextJob::FRONT_COLOR,a4],d3
    moveq #0,d4
    CountLine:
    addq.w #1,d4
    rol [TextJob::SKEW_MASK,a4]
    bcc CountLine
    sub.w d4,[TextJob::LINES,a4]
    ble TakeRest
    bsr.w BlitPlanes::Count
    move.w [a5],d7
    ori.w #BLITTER_GO,d7
    muls [TextJob::SOURCE_BYTES,a4],d4
    suba.l d4,a0
    movea.l [BlitterTarget - BlitterControl,a5],a1
    suba.w [TextJob::PLANES_BACK,a4],a1

    ; What is left of the lines. The blitter's own registers have what the last run ended with.
    move.w [TextJob::SKEW_ROUTINE,a4],d4
    jmp [SkewNarrow,pc,d4.w]
    TakeRest:
    add.w [TextJob::LINES,a4],d4
    bra.w BlitPlanes::Count
.endproc

;; Has <SkewText>'s next group start a pixel further to the right, for a source of one word a line. The masks move by a
;; pixel, with which the target can get a word more at the end or one less at the start.
;; In: d0 = the masks; d7 = the control word; a1 = the target; a4 = <TextJob>; a5 = <BlitterControl>
;; Out: d0, d7, a1 = the same for the next group
;; Uses: d6
.proc SkewNarrow
    ; D7's low 4 bits are how far the blitter moves the source to the right.
    addq.w #1,d7
    bclr #4,d7
    beq MoveMasks
    move.w #2,[BlitterSourceStep - BlitterControl,a5]
    MoveMasks:
    lsr.l #1,d0
    cmpi.w #FIRST_PIXEL,d0
    bne TestFirst
    ori.w #BLITTER_SKIPS_LAST,d7
    move.w [BlitterTargetSkip - BlitterControl,a5],d6
    sub.w [BlitterTargetStep - BlitterControl,a5],d6
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    addq.w #1,[BlitterColumns - BlitterControl,a5]
    TestFirst:
    cmpi.l #WORD_LIMIT,d0
    bcc.w SkewText::NextGroup
    swap d0
    move.w [BlitterTargetStep - BlitterControl,a5],d6
    add.w d6,[BlitterTargetSkip - BlitterControl,a5]
    adda.w d6,a1
    subq.w #1,[BlitterColumns - BlitterControl,a5]
    andi.w #~BLITTER_SKIPS_LAST & $FFFF,d7
    move.w d7,d6
    andi.w #LAST_PIXEL,d6
    beq.w SkewText::NextGroup
    move.w #$FFFE,[BlitterSourceStep - BlitterControl,a5]
    bra.w SkewText::NextGroup
.endproc

;; <SkewNarrow> for a source of two words a line, whose last column is further left in its word than its first when the
;; target has more than one word. Its sides may each be in the target's one word or in two. It takes and leaves what
;; <SkewNarrow> does.
;; Uses: d6
.proc SkewTwoWords
    addq.w #1,d7
    bclr #4,d7
    beq MoveMasks
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    MoveMasks:
    lsr.l #1,d0
    cmpi.l #WORD_LIMIT,d0
    bcc TestLast
    swap d0
    move.w [BlitterTargetStep - BlitterControl,a5],d6
    add.w d6,[BlitterTargetSkip - BlitterControl,a5]
    adda.w d6,a1
    subq.w #1,[BlitterColumns - BlitterControl,a5]
    andi.w #~BLITTER_SKIPS_LAST & $FFFF,d7
    ori.w #BLITTER_READ_AHEAD,d7
    TestLast:
    cmpi.w #FIRST_PIXEL,d0
    bne.w SkewText::NextGroup
    move.w [BlitterTargetSkip - BlitterControl,a5],d6
    sub.w [BlitterTargetStep - BlitterControl,a5],d6
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    addq.w #1,[BlitterColumns - BlitterControl,a5]
    ori.w #BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST,d7
    move.w d7,d6
    andi.w #LAST_PIXEL,d6
    bne.w SkewText::NextGroup
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    bra.w SkewText::NextGroup
.endproc

;; <SkewNarrow> for a target of more than one word and a source of more than two, whose last column is further left in
;; its word than its first. It takes and leaves what <SkewNarrow> does.
;; Uses: d6
.proc SkewWideOver
    addq.w #1,d7
    bclr #4,d7
    beq MoveMasks
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    MoveMasks:
    lsr.l #1,d0
    roxr.l #1,d6
    cmpi.l #WORD_LIMIT,d0
    bcc TestLast
    ext.l d0
    move.w [BlitterTargetStep - BlitterControl,a5],d6
    add.w d6,[BlitterTargetSkip - BlitterControl,a5]
    adda.w d6,a1
    subq.w #1,[BlitterColumns - BlitterControl,a5]
    ori.w #BLITTER_READ_AHEAD,d7
    andi.w #~BLITTER_SKIPS_LAST & $FFFF,d7
    TestLast:
    lsl.l #1,d6
    bcc.w SkewText::NextGroup
    move.w #FIRST_PIXEL,d0
    move.w [BlitterTargetSkip - BlitterControl,a5],d6
    sub.w [BlitterTargetStep - BlitterControl,a5],d6
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    addq.w #1,[BlitterColumns - BlitterControl,a5]
    ori.w #BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST,d7
    move.w d7,d6
    andi.w #LAST_PIXEL,d6
    bne.w SkewText::NextGroup
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    bra.w SkewText::NextGroup
.endproc

;; <SkewWideOver> for a source of two words or more whose last column isn't further left in its word than its first. It
;; takes and leaves what <SkewWideOver> does.
;; Uses: d6
.proc SkewWide
    addq.w #1,d7
    bclr #4,d7
    beq MoveMasks
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    MoveMasks:
    lsr.l #1,d0
    bcc TestFirst
    move.w #FIRST_PIXEL,d0
    move.w [BlitterTargetSkip - BlitterControl,a5],d6
    sub.w [BlitterTargetStep - BlitterControl,a5],d6
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    addq.w #1,[BlitterColumns - BlitterControl,a5]
    andi.w #~BLITTER_READ_AHEAD & $FFFF,d7
    ori.w #BLITTER_SKIPS_LAST,d7
    TestFirst:
    cmpi.l #WORD_LIMIT,d0
    bcc.w SkewText::NextGroup
    ext.l d0
    move.w [BlitterTargetStep - BlitterControl,a5],d6
    add.w d6,[BlitterTargetSkip - BlitterControl,a5]
    adda.w d6,a1
    subq.w #1,[BlitterColumns - BlitterControl,a5]
    ori.w #BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST,d7
    move.w d7,d6
    andi.w #LAST_PIXEL,d6
    bne.w SkewText::NextGroup
    andi.w #~(BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST) & $FFFF,d7
    bra.w SkewText::NextGroup
.endproc

;; Makes a line of a character larger or smaller, by <ScaleStep>.
;; In: a0 = the line's word with the first pixel; a1 = where the line goes; a6 = <ScreenPlanes>; d1 = the bytes from
;;   there to the next line; d2 = <ScaleStep>; d3 = the first pixel's bit; d4 = <FIRST_PIXEL>, the target's first bit;
;;   d7 = bit 31 set to make it larger; ScaleSum = the fraction to start with; TextWidth = the pixels
;; Out: a1 = the next line's place
;; Uses: d0, a2
.proc ScaleRow
    movem.l d3-d7/a0-a1,-[a7]

    ; A pixel is written when its fraction carries, and to make the text larger once in any case.
    clr.w d0
    move.w [TextWidth - ScreenPlanes,a6],d5
    subq.w #1,d5
    move.w [ScaleSum - ScreenPlanes,a6],d7
    bra GetWord
    NextPixel:
    ror.w #1,d3
    bcc TestPixel
    GetWord:
    movea.w [a0]+,a2
    TestPixel:
    move.w a2,d6
    and.w d3,d6
    bne HasPixel
    tst.l d7
    bmi SkipLarger
    add.w d2,d7
    bcc CountPixel
    bra StepBit
    SkipLarger:
    add.w d2,d7
    bcc StepBit
    ror.w #1,d4
    bcc StepBit
    move.w d0,[a1]+
    clr.w d0
    bra StepBit
    HasPixel:
    add.w d2,d7
    bcc TestLarger
    or.w d4,d0
    ror.w #1,d4
    bcc TestLarger
    move.w d0,[a1]+
    clr.w d0
    TestLarger:
    tst.l d7
    bpl CountPixel
    or.w d4,d0
    StepBit:
    ror.w #1,d4
    bcc CountPixel
    move.w d0,[a1]+
    clr.w d0
    CountPixel:
    dbf d5,NextPixel
    move.w d0,[a1]
    movem.l [a7]+,d3-d7/a0-a1
    adda.w d1,a1
    rts
.endproc
