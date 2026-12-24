; retrocore: style=strict
;; TOS: THE VDI'S CHARACTERS WITHOUT THE BLITTER
;;
;; <BlitText>'s work with the processor. Scaled, outlined and turned text, and slanted text that is cut off, is made in
;; the two halves of <EffectBuffer>. Thick, light and slanted text is otherwise made on the way to the screen. Thick and
;; light text have a routine each for lines of one or two words, for the middle words of longer lines, and for their
;; first and last ones. It goes on to the next effect's, and at last to the one that writes by the rule. The slant is
;; made before them in short lines, and between the lines in longer ones (<SkewLine>). Tos.asm describes the system as a
;; whole.

;; <DrawCharacter> without the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
.proc DrawText
    ; D0: the column. D1: the width that is needed. D2: the line. D3: the height. D6: the slant's part of the width.
    link a5,#PlainTextJob::NEXT_SCALE_SUM
    clr.w [PlainTextJob::IS_ON_ITS_SIDE,a5]
    move.w [TextEffects - ScreenPlanes,a6],-[a7]
    move.w [WriteMode - ScreenPlanes,a6],-[a7]
    move.w [SkewMask - ScreenPlanes,a6],-[a7]
    move.w [TextX - ScreenPlanes,a6],d0
    move.w [TextY - ScreenPlanes,a6],d2
    move.w [TextWidth - ScreenPlanes,a6],d1
    move.w [TextHeight - ScreenPlanes,a6],d3
    move.w [SkewLeft - ScreenPlanes,a6],d6
    add.w [SkewRight - ScreenPlanes,a6],d6
    movem.w d0-d3,-[a7]
    clr.w [PlainTextJob::BUFFER,a5]
    tst.w [Scales - ScreenPlanes,a6]
    beq AddEffects

    ; The size after scaling. The width is what the fractions of all of its pixels add up to, and the pixels themselves
    ; when it gets larger.
    move.w d0,-[a7]
    move.w d2,-[a7]
    move.w d1,-[a7]
    move.w d3,-[a7]
    bsr.w ScaleLength
    move.w [a7]+,d3
    move.w d0,d3
    move.w d0,[PlainTextJob::SCALED_HEIGHT,a5]
    move.w [a7]+,d2
    move.w [ScaleSum - ScreenPlanes,a6],d1
    move.w [ScaleStep - ScreenPlanes,a6],d0
    move.w d3,-[a7]
    moveq #0,d3
    bra CountPixel
    Widen:
    add.w d0,d1
    bcc TestLarger
    addq.w #1,d3
    TestLarger:
    btst #0,[ScalesUp + 1 - ScreenPlanes,a6]
    beq CountPixel
    addq.w #1,d3
    CountPixel:
    dbf d2,Widen
    move.w d1,[PlainTextJob::NEXT_SCALE_SUM,a5]
    move.w d3,d1
    move.w d3,[PlainTextJob::SCALED_WIDTH,a5]
    move.w [a7]+,d3
    move.w [a7]+,d2
    move.w [a7]+,d0
    .if TOS_VERSION >= $104
    tst.w d1
    beq.w DrawTextToScreen::RestoreText
    .endif

    ; What the effects need. In a font whose characters are all equally wide, thick text is counted as no wider. In the
    ; buffer it gets wider all the same, which the place of turned text and the test for the rectangle leave out.
    AddEffects:
    clr.w [PlainTextJob::THICKNESS,a5]
    btst #TextEffect::THICK,[TextEffects + 1 - ScreenPlanes,a6]
    beq TestSkewed
    move.w [ThickPixels - ScreenPlanes,a6],d4
    bne AddThickness
    andi.w #~(1 << TextEffect::THICK) & $FFFF,[TextEffects - ScreenPlanes,a6]
    AddThickness:
    tst.w [IsMonospaced - ScreenPlanes,a6]
    bne TestSkewed
    add.w d4,d1
    TestSkewed:
    btst #TextEffect::SKEWED,[TextEffects + 1 - ScreenPlanes,a6]
    beq TestOutlined
    add.w d6,d1
    TestOutlined:
    btst #TextEffect::OUTLINED,[TextEffects + 1 - ScreenPlanes,a6]
    beq TurnPlace
    addq.w #2,d1
    addq.w #2,d3

    ; The left upper corner of turned text: at 90 degrees the text goes up from its place, and at 180 degrees to the
    ; left. At 90 and 270 degrees the width and the height change places.
    TurnPlace:
    move.w [TextAngle - ScreenPlanes,a6],d4
    beq TestClip
    cmp.w #ANGLE_90,d4
    bne Test180
    sub.w d1,d2
    move.w d2,[TextY - ScreenPlanes,a6]
    exg d1,d3
    bra TestClip
    Test180:
    cmp.w #ANGLE_180,d4
    bne SwapSize
    sub.w d1,d0
    move.w d0,[TextX - ScreenPlanes,a6]
    bra TestClip
    SwapSize:
    exg d1,d3

    ; D5 isn't 0 when something is cut off. A character that is outside as a whole isn't drawn.
    TestClip:
    moveq #0,d5
    tst.w [Clips - ScreenPlanes,a6]
    beq GetSource
    cmp.w [ClipTop - ScreenPlanes,a6],d2
    bge TestBottom
    add.w d3,d2
    addq.w #1,d5
    cmp.w [ClipTop - ScreenPlanes,a6],d2
    bgt TestLeft
    bra.w DrawTextToScreen::RestoreText
    TestBottom:
    cmp.w [ClipBottom - ScreenPlanes,a6],d2
    bgt.w DrawTextToScreen::RestoreText
    add.w d3,d2
    subq.w #1,d2
    sub.w [ClipBottom - ScreenPlanes,a6],d2
    ble TestLeft
    addq.w #1,d5
    TestLeft:
    cmp.w [ClipLeft - ScreenPlanes,a6],d0
    bge TestRight
    add.w d1,d0
    addq.w #1,d5
    cmp.w [ClipLeft - ScreenPlanes,a6],d0
    bgt GetSource
    bra.w DrawTextToScreen::RestoreText
    TestRight:
    cmp.w [ClipRight - ScreenPlanes,a6],d0
    bgt.w DrawTextToScreen::RestoreText
    add.w d1,d0
    subq.w #1,d0
    cmp.w [ClipRight - ScreenPlanes,a6],d0
    ble GetSource
    addq.w #1,d5
    GetSource:
    move.w [FontBytes - ScreenPlanes,a6],[PlainTextJob::SOURCE_BYTES,a5]
    move.l [FontData - ScreenPlanes,a6],[PlainTextJob::SOURCE,a5]
    tst.w [Scales - ScreenPlanes,a6]
    beq TestEffects
    movem.l d0-d7,-[a7]
    bsr.w ScaleText
    movem.l [a7]+,d0-d7

    ; Turned and outlined text needs a buffer, and slanted text that is cut off.
    TestEffects:
    move.w [TextEffects - ScreenPlanes,a6],d1
    andi.w #1 << TextEffect::THICK | 1 << TextEffect::SKEWED | 1 << TextEffect::OUTLINED,d1
    beq.w TestAngle
    tst.w [TextAngle - ScreenPlanes,a6]
    bne UseBuffer
    btst #2,d1
    beq TestOutline
    tst.w d5
    bne UseBuffer
    TestOutline:
    btst #4,d1
    beq.w TestAngle

    ; The source for a run into the buffer, from the last line up.
    UseBuffer:
    move.w [SourceX - ScreenPlanes,a6],d0
    move.w d0,d2
    andi.w #LAST_PIXEL,d2
    move.w d2,[PlainTextJob::SOURCE_BIT,a5]
    lsr.w #4,d0
    add.w d0,d0
    move.w [SourceY - ScreenPlanes,a6],d2
    move.w [TextHeight - ScreenPlanes,a6],[PlainTextJob::LINES,a5]
    add.w [PlainTextJob::LINES,a5],d2
    subq.w #1,d2
    mulu [PlainTextJob::SOURCE_BYTES,a5],d2
    neg.w [PlainTextJob::SOURCE_BYTES,a5]
    movea.l [PlainTextJob::SOURCE,a5],a0
    adda.w d0,a0
    adda.l d2,a0

    ; The room that the character needs there. Outlined text starts a pixel to the right, and has a pixel more on all
    ; sides.
    move.w [TextWidth - ScreenPlanes,a6],d0
    move.w [ThickPixels - ScreenPlanes,a6],d1
    btst #TextEffect::THICK,[TextEffects + 1 - ScreenPlanes,a6]
    beq GetHeight
    add.w d1,d0
    move.w d1,[PlainTextJob::THICKNESS,a5]
    GetHeight:
    clr.w [PlainTextJob::TARGET_BIT,a5]
    move.w [TextHeight - ScreenPlanes,a6],d1
    move.w [TextEffects - ScreenPlanes,a6],d2
    btst #4,d2
    beq GetBuffer
    addq.w #3,d0
    addq.w #1,[PlainTextJob::TARGET_BIT,a5]
    addq.w #2,[TextHeight - ScreenPlanes,a6]
    addq.w #3,d1
    GetBuffer:
    move.w d0,[PlainTextJob::COLUMNS,a5]
    add.w d6,d0
    move.w d0,[TextWidth - ScreenPlanes,a6]
    lsr.w #4,d0
    add.w d0,d0
    addq.w #2,d0
    neg.w d0
    move.w d0,[PlainTextJob::TARGET_BYTES,a5]
    neg.w d0
    subq.w #1,d1
    mulu d1,d0
    bsr.w TakeBuffer
    move.l a1,-[a7]

    ; The buffer is cleared for text that is outlined or slanted.
    btst #4,d2
    bne Clear
    btst #2,d2
    beq DrawToBuffer
    Clear:
    move.l a1,-[a7]
    move.w d0,d3
    sub.w [PlainTextJob::TARGET_BYTES,a5],d3
    lsr.w #1,d3
    moveq #0,d1
    bra CountClear
    ClearWord:
    move.w d1,[a1]+
    CountClear:
    dbf d3,ClearWord
    movea.l [a7]+,a1
    btst #4,d2
    beq DrawToBuffer
    subq.w #3,[PlainTextJob::COLUMNS,a5]
    subq.w #1,[TextWidth - ScreenPlanes,a6]
    add.w [PlainTextJob::TARGET_BYTES,a5],d0
    DrawToBuffer:
    adda.w d0,a1

    ; The run makes the character thick and slanted, as one plane and without a change of its colors.
    move.w [WriteMode - ScreenPlanes,a6],-[a7]
    move.w [TextEffects - ScreenPlanes,a6],-[a7]
    move.w #LOGIC_MODES + LogicRules::COPY,[WriteMode - ScreenPlanes,a6]
    move.w #1,[PlainTextJob::FRONT_COLOR,a5]
    clr.w [PlainTextJob::BACK_COLOR,a5]
    move.w #1,[PlainTextJob::PLANES,a5]
    move.w #2,[PlainTextJob::TARGET_STEP,a5]
    andi.w #1 << TextEffect::THICK | 1 << TextEffect::SKEWED,[TextEffects - ScreenPlanes,a6]
    bsr.w DrawPlanes
    move.w [a7]+,[TextEffects - ScreenPlanes,a6]
    move.w [a7]+,[WriteMode - ScreenPlanes,a6]
    movea.l [a7]+,a1

    ; The buffer is the source from here on, and has the two effects.
    move.w [PlainTextJob::TARGET_BYTES,a5],d7
    neg.w d7
    move.w d7,[PlainTextJob::SOURCE_BYTES,a5]
    movea.l a1,a0
    move.l a0,[PlainTextJob::SOURCE,a5]
    btst #TextEffect::OUTLINED,[TextEffects + 1 - ScreenPlanes,a6]
    beq SetSource
    ext.l d7
    add.l d7,[PlainTextJob::SOURCE,a5]
    bsr.w OutlineText
    SetSource:
    clr.w [SourceX - ScreenPlanes,a6]
    clr.w [SourceY - ScreenPlanes,a6]
    andi.w #~(1 << TextEffect::THICK | 1 << TextEffect::SKEWED) & $FFFF,[TextEffects - ScreenPlanes,a6]
    TestAngle:
    tst.w [TextAngle - ScreenPlanes,a6]
    beq TestThick
    bsr.w TurnText
    TestThick:
    btst #TextEffect::THICK,[TextEffects + 1 - ScreenPlanes,a6]
    beq Clip
    move.w [ThickPixels - ScreenPlanes,a6],d0
    tst.w [IsMonospaced - ScreenPlanes,a6]
    bne SetThickness
    add.w d0,[TextWidth - ScreenPlanes,a6]
    SetThickness:
    move.w d0,[PlainTextJob::THICKNESS,a5]

    ; What is cut off at each side.
    Clip:
    tst.w [Clips - ScreenPlanes,a6]
    beq.w DrawTextToScreen
    move.w [TextY - ScreenPlanes,a6],d0
    cmp.w [ClipTop - ScreenPlanes,a6],d0
    bge ClipLower
    add.w [TextHeight - ScreenPlanes,a6],d0
    cmp.w [ClipTop - ScreenPlanes,a6],d0
    ble.w DrawTextToScreen::RestoreText
    sub.w [ClipTop - ScreenPlanes,a6],d0
    move.w [TextHeight - ScreenPlanes,a6],d1
    move.w d0,[TextHeight - ScreenPlanes,a6]
    sub.w d0,d1
    add.w d1,[SourceY - ScreenPlanes,a6]
    move.w [ClipTop - ScreenPlanes,a6],d0
    move.w d0,[TextY - ScreenPlanes,a6]
    ClipLower:
    cmp.w [ClipBottom - ScreenPlanes,a6],d0
    bgt.w DrawTextToScreen::RestoreText
    add.w [TextHeight - ScreenPlanes,a6],d0
    subq.w #1,d0
    cmp.w [ClipBottom - ScreenPlanes,a6],d0
    ble ClipAtLeft
    sub.w [ClipBottom - ScreenPlanes,a6],d0
    sub.w d0,[TextHeight - ScreenPlanes,a6]
    ClipAtLeft:
    move.w [TextX - ScreenPlanes,a6],d0
    cmp.w [ClipLeft - ScreenPlanes,a6],d0
    bge ClipAtRight
    add.w [TextWidth - ScreenPlanes,a6],d0
    cmp.w [ClipLeft - ScreenPlanes,a6],d0
    ble.w DrawTextToScreen::RestoreText
    sub.w [ClipLeft - ScreenPlanes,a6],d0
    move.w [TextWidth - ScreenPlanes,a6],d1
    move.w d0,[TextWidth - ScreenPlanes,a6]
    sub.w d0,d1
    add.w d1,[SourceX - ScreenPlanes,a6]
    move.w [ClipLeft - ScreenPlanes,a6],d0
    move.w d0,[TextX - ScreenPlanes,a6]
    ClipAtRight:
    cmp.w [ClipRight - ScreenPlanes,a6],d0
    bgt.w DrawTextToScreen::RestoreText
    add.w [TextWidth - ScreenPlanes,a6],d0
    subq.w #1,d0
    cmp.w [ClipRight - ScreenPlanes,a6],d0
    ble GoOn
    sub.w [ClipRight - ScreenPlanes,a6],d0
    sub.w d0,[TextWidth - ScreenPlanes,a6]
    GoOn:
    bra DrawTextToScreen
.endproc

;; <PlaneSteps> again.
TextPlaneSteps:
    .byte $02, $04, 0, $08

;; The last run of <DrawText>, onto the screen, and the next character's place.
;; In: a5 = <DrawText>'s frame, <PlainTextJob>; a6 = <ScreenPlanes>; a7 = the stack, as <DrawText> has it
.proc DrawTextToScreen
    move.w [TextFront - ScreenPlanes,a6],[PlainTextJob::FRONT_COLOR,a5]
    move.w [TextBack - ScreenPlanes,a6],[PlainTextJob::BACK_COLOR,a5]
    move.w [0,a6],d0
    move.w d0,[PlainTextJob::PLANES,a5]
    move.b [TextPlaneSteps - 1,pc,d0.w],d0
    move.w d0,[PlainTextJob::TARGET_STEP,a5]
    move.w [SourceX - ScreenPlanes,a6],d0
    move.w d0,d2
    andi.w #LAST_PIXEL,d2
    move.w d2,[PlainTextJob::SOURCE_BIT,a5]
    lsr.w #4,d0
    add.w d0,d0
    move.w [TextHeight - ScreenPlanes,a6],d2
    move.w d2,[PlainTextJob::LINES,a5]
    add.w [SourceY - ScreenPlanes,a6],d2
    subq.w #1,d2
    mulu [PlainTextJob::SOURCE_BYTES,a5],d2
    neg.w [PlainTextJob::SOURCE_BYTES,a5]
    movea.l [PlainTextJob::SOURCE,a5],a0
    adda.w d0,a0
    adda.l d2,a0
    move.w [TextWidth - ScreenPlanes,a6],[PlainTextJob::COLUMNS,a5]
    move.w [TextY - ScreenPlanes,a6],d1
    add.w [TextHeight - ScreenPlanes,a6],d1
    subq.w #1,d1
    move.w [TextX - ScreenPlanes,a6],d0
    jsr [GetPixelPlace]
    movea.l [_v_bas_ad],a1
    adda.l d1,a1
    move.w d0,[PlainTextJob::TARGET_BIT,a5]
    move.w [FormBytes - ScreenPlanes,a6],d0
    neg.w d0
    move.w d0,[PlainTextJob::TARGET_BYTES,a5]
    bsr.w DrawPlanes

    ; The variables get back what they were given with.
    RestoreText:
    movem.w [a7]+,d0-d3
    move.w d0,[TextX - ScreenPlanes,a6]
    move.w d1,[TextWidth - ScreenPlanes,a6]
    move.w d2,[TextY - ScreenPlanes,a6]
    move.w d3,[TextHeight - ScreenPlanes,a6]
    move.w [a7]+,[SkewMask - ScreenPlanes,a6]
    move.w [a7]+,[WriteMode - ScreenPlanes,a6]
    move.w [a7]+,[TextEffects - ScreenPlanes,a6]
    tst.w [Scales - ScreenPlanes,a6]
    beq AddOutline
    move.w [PlainTextJob::NEXT_SCALE_SUM,a5],[ScaleSum - ScreenPlanes,a6]
    move.w [PlainTextJob::SCALED_WIDTH,a5],d1
    move.w [PlainTextJob::SCALED_HEIGHT,a5],d3
    tst.w [PlainTextJob::IS_ON_ITS_SIDE,a5]
    beq AddOutline
    exg d1,d3

    ; The next character's place. Text that is outlined and thick moves by both, which it doesn't with the blitter.
    AddOutline:
    btst #TextEffect::OUTLINED,[TextEffects + 1 - ScreenPlanes,a6]
    beq AddThickness
    addq.w #2,d1
    addq.w #2,d3
    AddThickness:
    btst #TextEffect::THICK,[TextEffects + 1 - ScreenPlanes,a6]
    beq Advance
    tst.w [IsMonospaced - ScreenPlanes,a6]
    bne Advance
    add.w [ThickPixels - ScreenPlanes,a6],d1
    Advance:
    move.w [TextAngle - ScreenPlanes,a6],d0
    bne Test90
    add.w d1,[TextX - ScreenPlanes,a6]
    bra Return
    Test90:
    cmpi.w #ANGLE_90,d0
    bne Test180
    sub.w d1,[TextY - ScreenPlanes,a6]
    bra Return
    Test180:
    cmpi.w #ANGLE_180,d0
    bne GoDown
    sub.w d1,[TextX - ScreenPlanes,a6]
    bra Return
    GoDown:
    add.w d1,[TextY - ScreenPlanes,a6]
    Return:
    unlk a5
    movem.l [a7]+,a5-a6
    rts
.endproc

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, with the thick, light and
;; slanted effects.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a5 = <PlainTextJob>, with the size,
;;   the bits, the distances, the planes and the colors; a6 = <ScreenPlanes>. How to draw is in <WriteMode>,
;;   <TextEffects>, <LightMask> and <SkewMask>
;; Uses: d0-d7, a0-a4
.proc DrawPlanes
    ; How far the pixels move. To the left it is the same number, with the bit 15 set.
    move.w [PlainTextJob::TARGET_BIT,a5],d1
    sub.w [PlainTextJob::SOURCE_BIT,a5],d1
    move.w d1,d0
    bpl SetShift
    neg.w d1
    ori.w #MOVES_LEFT,d1
    addi.w #16,d0
    SetShift:
    move.w d1,[PlainTextJob::SHIFT,a5]
    lsl.w #1,d0
    lea [PixelsFrom],a2
    move.w [0,a2,d0.w],d0
    not.w d0
    move.w d0,[PlainTextJob::SHIFT_MASK,a5]

    ; The masks for the first word and the last, and the place <PlainTextJob::THICKNESS> columns before the end: there
    ; the character ended before it was thick. On the way to the screen, in a font of equal widths and in text that is
    ; cut off at the right, its own last columns are after that place and are lost.
    move.w [PlainTextJob::TARGET_BIT,a5],d0
    lsl.w #1,d0
    move.w [0,a2,d0.w],[PlainTextJob::FIRST_MASK,a5]
    lsr.w #1,d0
    add.w [PlainTextJob::COLUMNS,a5],d0
    move.w d0,d2
    sub.w [PlainTextJob::THICKNESS,a5],d2
    andi.w #LAST_PIXEL,d2
    lsl.w #1,d2
    move.w [0,a2,d2.w],d2
    not.w d2
    move.w d2,[PlainTextJob::THICK_MASK,a5]
    clr.w d4

    ; A pattern that slants nothing.
    move.w #FIRST_PIXEL,[PlainTextJob::SKEW_MASK,a5]
    moveq #-1,d3

    ; One word a line, two or more. Two are taken as more when the source or the target reaches the end of a long.
    cmpi.w #16,d0
    bhi HasMoreWords
    lsl.w #1,d0
    move.w [0,a2,d0.w],d1
    not.w d1
    and.w d1,[PlainTextJob::FIRST_MASK,a5]
    move.w #DrawOneWord::CountLine - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    bra CountWords
    HasMoreWords:
    move.w #DrawTwoWords::CountLine - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    move.w d0,d1
    lsr.w #4,d1
    subq.w #1,d1
    move.w d1,d3
    bne UseWords
    move.w [PlainTextJob::SOURCE_BIT,a5],d1
    add.w [PlainTextJob::COLUMNS,a5],d1
    cmpi.w #32,d1
    bcs GetLastMask
    UseWords:
    move.w #DrawWordsRight - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    tst.w [PlainTextJob::SHIFT,a5]
    bpl GetLastMask
    move.w #DrawWordsLeft - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    GetLastMask:
    andi.w #LAST_PIXEL,d0
    bne SetLastMask
    subq.w #1,d3
    move.w #16,d0
    SetLastMask:
    lsl.w #1,d0
    move.w [0,a2,d0.w],d4
    not.w d4

    ; The number of the word where the character ended before it was thick, from 1 on, and one more:
    ; <PlainTextJob::LINE_WORDS>.
    CountWords:
    move.w d3,[PlainTextJob::MIDDLE_WORDS,a5]
    move.w d4,[PlainTextJob::LAST_MASK,a5]
    addq.w #2,d3
    cmp.w d2,d4
    bcs SetWords
    addq.w #1,d3
    SetWords:
    move.b d3,[PlainTextJob::LINE_WORDS,a5]
    move.b d3,[PlainTextJob::WORDS_LEFT,a5]

    ; The rule by the way to draw, and the plane's bits of the text's color and the background's.
    NextPlane:
    move.w [WriteMode - ScreenPlanes,a6],d0
    lsr [PlainTextJob::FRONT_COLOR,a5]
    roxl.w #1,d0
    lsr [PlainTextJob::BACK_COLOR,a5]
    roxl.w #1,d0
    move.b [PlainTextRules,pc,d0.w],d0
    movea.w [MaskedRules,pc,d0.w],a2
    move.w a2,[PlainTextJob::SECOND_ROUTINE,a5]
    move.w a2,[PlainTextJob::FIRST_ROUTINE,a5]
    move.w a2,[PlainTextJob::EDGE_ROUTINE,a5]
    move.w [WholeRules,pc,d0.w],[PlainTextJob::MIDDLE_ROUTINE,a5]
    move.w [TextEffects - ScreenPlanes,a6],d0
    bne.w ChainEffects
    bra.w ChainEffects::DrawPlane
.endproc

;; For each of <LogicRules>, the routine that writes some of a word's bits, as the distance from <DrawOneWord>.
MaskedRules:
    .dbyt Masked0 - DrawOneWord
    .dbyt Masked1 - DrawOneWord
    .dbyt Masked2 - DrawOneWord
    .dbyt Masked3 - DrawOneWord
    .dbyt Masked4 - DrawOneWord
    .dbyt Masked5 - DrawOneWord
    .dbyt Masked6 - DrawOneWord
    .dbyt Masked7 - DrawOneWord
    .dbyt Masked8 - DrawOneWord
    .dbyt Masked9 - DrawOneWord
    .dbyt Masked10 - DrawOneWord
    .dbyt Masked11 - DrawOneWord
    .dbyt Masked12 - DrawOneWord
    .dbyt Masked13 - DrawOneWord
    .dbyt Masked14 - DrawOneWord
    .dbyt Masked15 - DrawOneWord

;; For each of <LogicRules>, the routine that writes a whole word, as the distance from <DrawOneWord>.
WholeRules:
    .dbyt Whole0 - DrawOneWord
    .dbyt Whole1 - DrawOneWord
    .dbyt Whole2 - DrawOneWord
    .dbyt Whole3 - DrawOneWord
    .dbyt Whole4 - DrawOneWord
    .dbyt Whole5 - DrawOneWord
    .dbyt Whole6 - DrawOneWord
    .dbyt Whole7 - DrawOneWord
    .dbyt Whole8 - DrawOneWord
    .dbyt Whole9 - DrawOneWord
    .dbyt Whole10 - DrawOneWord
    .dbyt Whole11 - DrawOneWord
    .dbyt Whole12 - DrawOneWord
    .dbyt Whole13 - DrawOneWord
    .dbyt Whole14 - DrawOneWord
    .dbyt Whole15 - DrawOneWord

;; <TextRules> again, doubled.
PlainTextRules:
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::CLEAR
    .byte 2 * LogicRules::COPY, 2 * LogicRules::COPY
    .byte 2 * LogicRules::ERASE, 2 * LogicRules::ERASE
    .byte 2 * LogicRules::OR, 2 * LogicRules::OR
    .byte 2 * LogicRules::XOR, 2 * LogicRules::XOR
    .byte 2 * LogicRules::XOR, 2 * LogicRules::XOR
    .byte 2 * LogicRules::AND, 2 * LogicRules::AND
    .byte 2 * LogicRules::OR_INVERTED, 2 * LogicRules::OR_INVERTED
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::NAND
    .byte 2 * LogicRules::AND, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::OR_INVERTED
    .byte 2 * LogicRules::AND_INVERTED_TARGET, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::COPY_INVERTED
    .byte 2 * LogicRules::COPY, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::OR_INVERTED_TARGET
    .byte 2 * LogicRules::ERASE, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::INVERT
    .byte 2 * LogicRules::KEEP, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::EQUAL
    .byte 2 * LogicRules::XOR, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::NOR
    .byte 2 * LogicRules::OR, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::OR
    .byte 2 * LogicRules::NOR, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::XOR
    .byte 2 * LogicRules::EQUAL, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::KEEP
    .byte 2 * LogicRules::INVERT, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::ERASE
    .byte 2 * LogicRules::OR_INVERTED_TARGET, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::COPY
    .byte 2 * LogicRules::COPY_INVERTED, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::AND_INVERTED_TARGET
    .byte 2 * LogicRules::OR_INVERTED, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::AND
    .byte 2 * LogicRules::NAND, 2 * LogicRules::SET
    .byte 2 * LogicRules::CLEAR, 2 * LogicRules::CLEAR
    .byte 2 * LogicRules::SET, 2 * LogicRules::SET

    .byte "  Dave StaUgas loves Bea Hablig Nu"

;; Puts the effects in front of the rule's routines, and draws the plane.
;; In: d0 = <TextEffects>; the rest as for <DrawPlanes>
.proc ChainEffects
    btst #TextEffect::LIGHT,d0
    beq TestThick
    move.w [LightMask - ScreenPlanes,a6],[PlainTextJob::LIGHT_MASK,a5]
    move.w [PlainTextJob::FIRST_ROUTINE,a5],[PlainTextJob::FIRST_AFTER_LIGHT,a5]
    move.w #LightenFirst - DrawOneWord,[PlainTextJob::FIRST_ROUTINE,a5]
    move.w [PlainTextJob::EDGE_ROUTINE,a5],[PlainTextJob::EDGE_AFTER_LIGHT,a5]
    move.w #LightenEdge - DrawOneWord,[PlainTextJob::EDGE_ROUTINE,a5]
    move.w [PlainTextJob::MIDDLE_ROUTINE,a5],[PlainTextJob::MIDDLE_AFTER_LIGHT,a5]
    move.w #LightenMiddle - DrawOneWord,[PlainTextJob::MIDDLE_ROUTINE,a5]
    TestThick:
    btst #TextEffect::THICK,d0
    beq TestSkewed
    clr.w [PlainTextJob::THICK_REST,a5]
    move.w [PlainTextJob::FIRST_ROUTINE,a5],[PlainTextJob::FIRST_AFTER_THICK,a5]
    move.w #ThickenFirst - DrawOneWord,[PlainTextJob::FIRST_ROUTINE,a5]
    move.w [PlainTextJob::EDGE_ROUTINE,a5],[PlainTextJob::EDGE_AFTER_THICK,a5]
    move.w #ThickenEdge - DrawOneWord,[PlainTextJob::EDGE_ROUTINE,a5]
    move.w [PlainTextJob::MIDDLE_ROUTINE,a5],[PlainTextJob::MIDDLE_AFTER_THICK,a5]
    move.w #ThickenMiddle - DrawOneWord,[PlainTextJob::MIDDLE_ROUTINE,a5]
    TestSkewed:
    btst #TextEffect::SKEWED,d0
    beq DrawPlane

    ; Slanted text may move into a word more.
    move.w [SkewMask - ScreenPlanes,a6],[PlainTextJob::SKEW_MASK,a5]
    move.w [PlainTextJob::FIRST_ROUTINE,a5],[PlainTextJob::FIRST_AFTER_SKEW,a5]
    move.w #SkewFirst - DrawOneWord,[PlainTextJob::FIRST_ROUTINE,a5]
    cmpi.w #DrawOneWord::CountLine - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    bne TestTwoWords
    clr.w [PlainTextJob::MIDDLE_WORDS,a5]
    move.w #DrawTwoWords::CountLine - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    bra DrawPlane
    TestTwoWords:
    cmpi.w #DrawTwoWords::CountLine - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    bne DrawPlane
    cmpi.w #16,[PlainTextJob::COLUMNS,a5]
    bls DrawPlane
    move.w #DrawWordsRight - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]
    tst.w [PlainTextJob::SHIFT,a5]
    bpl DrawPlane
    move.w #DrawWordsLeft - DrawOneWord,[PlainTextJob::LINE_ROUTINE,a5]

    ; The slant changes the masks, so that they are made anew for the next plane.
    DrawPlane:
    move.w [PlainTextJob::FIRST_MASK,a5],d2
    move.w [PlainTextJob::LINES,a5],d3
    movea.l #DrawOneWord,a3
    movea.w [PlainTextJob::LINE_ROUTINE,a5],a4
    movem.l a0-a1,-[a7]
    jsr [0,a3,a4.w]
    movem.l [a7]+,a0-a1
    addq.l #2,a1
    subq.w #1,[PlainTextJob::PLANES,a5]
    bne NextPlane
    rts
    NextPlane:
    btst #TextEffect::SKEWED,[TextEffects + 1 - ScreenPlanes,a6]
    beq.w DrawPlanes::NextPlane
    bra.w DrawPlanes
.endproc

;; Draws the lines of a character that is in one word a line. It starts at `DrawOneWord::CountLine`. The other routines'
;; distances count from here.
;; In: a0 = the source's word; a1 = the target's; a3 = <DrawOneWord>; a5 = <PlainTextJob>; d2 = the bits to write; d3 =
;;   the lines
;; Uses: d0-d7, a0, a1, a4
.proc DrawOneWord
    move.w [a1],d4
    move.l [a0],d0
    move.w [PlainTextJob::SHIFT,a5],d1
    bmi MoveLeft
    lsr.l d1,d0
    bra Write
    MoveLeft:
    lsl.l d1,d0
    Write:
    swap d0
    move.w d0,d1
    swap d0
    movea.w [PlainTextJob::FIRST_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a0
    adda.w [PlainTextJob::TARGET_BYTES,a5],a1
    CountLine:
    dbf d3,DrawOneWord
    rts
.endproc

;; Draws the lines of a character that is in two words a line. It starts at `DrawTwoWords::CountLine`. It takes what
;; <DrawOneWord> does.
;; Uses: d0-d7, a0, a1, a4
.proc DrawTwoWords
    move.w [a1],d4
    move.l [a0],d0
    move.w [PlainTextJob::SHIFT,a5],d1
    bmi MoveLeft
    lsr.l d1,d0
    bra Write
    MoveLeft:
    lsl.l d1,d0
    Write:
    swap d0
    move.w d0,d1
    swap d0
    move.w [PlainTextJob::FIRST_MASK,a5],d2
    movea.w [PlainTextJob::FIRST_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    move.w d0,d1
    move.w [PlainTextJob::TARGET_STEP,a5],d5
    move.w [0,a1,d5.w],d4
    move.w [PlainTextJob::LAST_MASK,a5],d2
    movea.w [PlainTextJob::SECOND_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[0,a1,d5.w]
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a0
    adda.w [PlainTextJob::TARGET_BYTES,a5],a1
    CountLine:
    dbf d3,DrawTwoWords
    rts
.endproc

;; Draws the lines of a character that is in more words a line, or needs more than a long of the source, and whose
;; pixels move to the left. It takes what <DrawOneWord> does, but not D2.
;; Uses: d0-d7, a0, a1, a4
.proc DrawWordsLeft
    ; D0's low word is what the source has for the next word. D7: the middle words that are left.
    movem.l a0-a1,-[a7]
    move.w [PlainTextJob::MIDDLE_WORDS,a5],d7
    move.l [a0]+,d0
    move.w [a1],d4
    move.w [PlainTextJob::SHIFT,a5],d1
    lsl.l d1,d0
    swap d0
    move.w d0,d1
    swap d0
    move.w [PlainTextJob::FIRST_MASK,a5],d2
    movea.w [PlainTextJob::EDGE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    move.w [PlainTextJob::SHIFT_MASK,a5],d2

    ; A word is made of two of the source: the mask in D2 says which bits come from the one before.
    NextWord:
    move.w d0,d4
    and.w d2,d4
    move.w [a0]+,d0
    swap d0
    move.w d1,d0
    swap d0
    move.w [PlainTextJob::SHIFT,a5],d1
    lsl.l d1,d0
    swap d0
    move.w d0,d1
    swap d0
    not.w d2
    and.w d2,d1
    not.w d2
    eor.w d4,d1
    move.w [a1],d4
    tst.w d7
    beq DrawLast
    movea.w [PlainTextJob::MIDDLE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    subq.w #1,d7
    bra NextWord
    DrawLast:
    move.w [PlainTextJob::LAST_MASK,a5],d2
    movea.w [PlainTextJob::EDGE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    movem.l [a7]+,a0-a1
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a0
    adda.w [PlainTextJob::TARGET_BYTES,a5],a1
    clr.w [PlainTextJob::THICK_REST,a5]
    subq.w #1,d3
    beq Return
    rol [PlainTextJob::LIGHT_MASK,a5]
    btst #2,[$5B,a6]
    bne.w SkewLine
    bra.w DrawWordsLeft
    Return:
    rts
.endproc

;; <DrawWordsLeft> for pixels that move to the right or stay. It takes what <DrawWordsLeft> does.
;; Uses: d0-d7, a0, a1, a4
.proc DrawWordsRight
    ; D0's low word is what the source has for the next word. D7: the middle words that are left.
    movem.l a0-a1,-[a7]
    move.w [PlainTextJob::MIDDLE_WORDS,a5],d7
    move.w [a0]+,d0
    swap d0
    move.w [a1],d4
    move.w [PlainTextJob::SHIFT,a5],d1
    lsr.l d1,d0
    swap d0
    move.w d0,d1
    swap d0
    move.w [PlainTextJob::FIRST_MASK,a5],d2
    movea.w [PlainTextJob::EDGE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    move.w [PlainTextJob::SHIFT_MASK,a5],d2
    NextWord:
    move.w d0,d4
    and.w d2,d4
    swap d0
    move.w [a0]+,d0
    swap d0
    move.w [PlainTextJob::SHIFT,a5],d1
    lsr.l d1,d0
    swap d0
    move.w d0,d1
    swap d0
    not.w d2
    and.w d2,d1
    not.w d2
    eor.w d4,d1
    move.w [a1],d4
    tst.w d7
    beq DrawLast
    movea.w [PlainTextJob::MIDDLE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    subq.w #1,d7
    bra NextWord
    DrawLast:
    move.w [PlainTextJob::LAST_MASK,a5],d2
    movea.w [PlainTextJob::EDGE_ROUTINE,a5],a4
    jsr [0,a3,a4.w]
    move.w d1,[a1]
    movem.l [a7]+,a0-a1
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a0
    adda.w [PlainTextJob::TARGET_BYTES,a5],a1
    clr.w [PlainTextJob::THICK_REST,a5]
    subq.w #1,d3
    beq Return
    rol [PlainTextJob::LIGHT_MASK,a5]
    btst #2,[$5B,a6]
    bne.w SkewLine
    bra.w DrawWordsRight
    Return:
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Masked0
    not.w d2
    and.w d2,d4
    not.w d2
    move.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::AND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked1
    not.w d2
    or.w d2,d1
    not.w d2
    and.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked2
    not.w d1
    and.w d2,d1
    or.w d4,d1
    eor.w d2,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::COPY>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked3
    eor.w d4,d1
    and.w d2,d1
    eor.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked4
    and.w d2,d1
    not.w d1
    and.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked5
    move.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::XOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked6
    and.w d2,d1
    eor.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::OR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked7
    and.w d2,d1
    or.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::NOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked8
    and.w d2,d1
    or.w d4,d1
    eor.w d2,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked9
    and.w d2,d1
    eor.w d4,d1
    eor.w d2,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked10
    move.w d4,d1
    eor.w d2,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Masked11
    eor.w d2,d4
    and.w d2,d1
    or.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked12
    eor.w d4,d1
    and.w d2,d1
    eor.w d4,d1
    eor.w d2,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
.proc Masked13
    not.w d1
    and.w d2,d1
    or.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::NAND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Masked14
    not.w d1
    and.w d2,d1
    eor.w d2,d4
    or.w d4,d1
    rts
.endproc

;; Writes the bits of a mask by the rule <LogicRules::SET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Masked15
    or.w d2,d4
    move.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole0
    moveq #0,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::AND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole1
    and.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Whole2
    not.w d4
    and.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::COPY>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole3
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole4
    not.w d1
    and.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole5
    move.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::XOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole6
    eor.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::OR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole7
    or.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::NOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole8
    or.w d4,d1
    not.w d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole9
    eor.w d4,d1
    not.w d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole10
    move.w d4,d1
    not.w d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
.proc Whole11
    not.w d4
    or.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole12
    not.w d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole13
    not.w d1
    or.w d4,d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::NAND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole14
    and.w d4,d1
    not.w d1
    rts
.endproc

;; Writes a whole word by the rule <LogicRules::SET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
.proc Whole15
    moveq #-1,d1
    rts
.endproc

;; Makes text thick in a line's first word, or its only one, and in the word after it: each pixel is also drawn at the
;; right of itself, <PlainTextJob::THICKNESS> times.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 =
;;   <PlainTextJob>
;; Out: d0, d1 = the same, thick
;; Uses: d5-d7, a4
.proc ThickenFirst
    ; The place where the character ended before it was thick moves with a slanted line, which <SkewFirst> has just
    ; moved when the pattern's bit 0 is set.
    and.w d2,d1
    move.w [PlainTextJob::THICK_MASK,a5],d6
    btst #0,[PlainTextJob::SKEW_MASK + 1,a5]
    beq TestWords
    ori #EXTEND_FLAG,ccr
    roxr.w #1,d6
    bcc SetThickMask
    move.w #FIRST_PIXEL,d6
    SetThickMask:
    move.w d6,[PlainTextJob::THICK_MASK,a5]

    ; What is right of that place is left out: it is in this word or in the next one.
    TestWords:
    tst.w [PlainTextJob::MIDDLE_WORDS,a5]
    bmi EndsHere
    cmp.w [PlainTextJob::LAST_MASK,a5],d6
    bcc EndsHere
    and.w d6,d0
    bra Widen
    EndsHere:
    clr.w d0
    and.w d6,d1

    ; Nor is what would leave the character when it gets thick.
    Widen:
    move.w [PlainTextJob::THICKNESS,a5],d6
    move.w d2,d5
    swap d5
    move.w [PlainTextJob::LAST_MASK,a5],d5
    lsl.l d6,d5
    swap d5
    move.w d5,d7
    swap d5
    and.w d7,d1
    and.w d5,d0
    swap d1
    move.w d0,d1
    bra CountPixels
    AddPixel:
    move.l d1,d0
    lsr.l #1,d0
    or.l d0,d1
    CountPixels:
    dbf d6,AddPixel
    move.w d1,d0
    swap d1
    movea.w [PlainTextJob::FIRST_AFTER_THICK,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Makes text thick in a middle word. What leaves the word goes into <PlainTextJob::THICK_REST> for the next one.
;; In: d1 = the word's pixels; d4 = the target; a3 = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d1 = the same, thick
;; Uses: d5, d6, a4
.proc ThickenMiddle
    subq.b #1,[PlainTextJob::WORDS_LEFT,a5]
    bne Widen
    and.w [PlainTextJob::THICK_MASK,a5],d1
    Widen:
    move.w [PlainTextJob::THICKNESS,a5],d6
    swap d1
    clr.w d1
    move.l d1,d5
    bra CountPixels
    AddPixel:
    lsr.l #1,d5
    or.l d5,d1
    CountPixels:
    dbf d6,AddPixel
    move.w d1,d5
    swap d1
    or.w [PlainTextJob::THICK_REST,a5],d1
    move.w d5,[PlainTextJob::THICK_REST,a5]
    movea.w [PlainTextJob::MIDDLE_AFTER_THICK,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Makes text thick in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d1 = the same, thick
;; Uses: d5-d7, a4
.proc ThickenEdge
    ; D6: the bits of the word where the character ended before it was thick.
    move.w [PlainTextJob::THICK_MASK,a5],d6

    ; <PlainTextJob::WORDS_LEFT> tells the first word from the last: it reaches 0 at the word where the character ended,
    ; which is the last one or the one before. For the first word it counts one more.
    subq.b #1,[PlainTextJob::WORDS_LEFT,a5]
    bmi IsAfterEnd
    beq HasEnd
    subq.b #1,[PlainTextJob::WORDS_LEFT,a5]
    bne IsFirst
    and.w d6,d1
    IsFirst:
    and.w [PlainTextJob::FIRST_MASK,a5],d1
    bra Widen
    IsAfterEnd:
    clr.w d1
    bra TestSkewed
    HasEnd:
    and.w d6,d1

    ; In the last word, what the next line has when <SkewLine> moves it: the place where the character ends, and the
    ; words up to it.
    TestSkewed:
    tst.w [PlainTextJob::SKEW_MASK,a5]
    bmi StartLine
    move.w [PlainTextJob::MIDDLE_WORDS,a5],d5
    addq.w #2,d5
    swap d7
    move.w [PlainTextJob::LAST_MASK,a5],d7
    ori #EXTEND_FLAG,ccr
    roxr.w #1,d7
    bcc TestFirstWord
    move.w #FIRST_PIXEL,d7
    addq.w #1,d5
    TestFirstWord:
    cmpi.w #1,[PlainTextJob::FIRST_MASK,a5]
    bne MoveEnd
    subq.w #1,d5
    MoveEnd:
    ori #EXTEND_FLAG,ccr
    roxr.w #1,d6
    bcc TestSameWord
    move.w #FIRST_PIXEL,d6
    TestSameWord:
    cmp.w d6,d7
    bcs SetEnd
    addq.w #1,d5
    SetEnd:
    swap d7
    move.w d6,[PlainTextJob::THICK_MASK,a5]
    move.b d5,[PlainTextJob::LINE_WORDS,a5]
    StartLine:
    move.b [PlainTextJob::LINE_WORDS,a5],[PlainTextJob::WORDS_LEFT,a5]
    Widen:
    move.w [PlainTextJob::THICKNESS,a5],d6
    swap d1
    clr.w d1
    move.l d1,d5
    bra CountPixels
    AddPixel:
    lsr.l #1,d5
    or.l d5,d1
    CountPixels:
    dbf d6,AddPixel
    move.w d1,d5
    swap d1
    or.w [PlainTextJob::THICK_REST,a5],d1
    move.w d5,[PlainTextJob::THICK_REST,a5]
    and.w d2,d1
    movea.w [PlainTextJob::EDGE_AFTER_THICK,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Thins text by <PlainTextJob::LIGHT_MASK> in a line's first word, or its only one, and in the word after it. The
;; pattern turns by a pixel for the next line.
;; In: d1 = the word's pixels; d0 = the next word's; a3 = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d0, d1 = the same, thinned
;; Uses: a4
.proc LightenFirst
    and.w [PlainTextJob::LIGHT_MASK,a5],d1
    and.w [PlainTextJob::LIGHT_MASK,a5],d0
    rol [PlainTextJob::LIGHT_MASK,a5]
    movea.w [PlainTextJob::FIRST_AFTER_LIGHT,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Thins text in a middle word.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d1 = the same, thinned
;; Uses: a4
.proc LightenMiddle
    and.w [PlainTextJob::LIGHT_MASK,a5],d1
    movea.w [PlainTextJob::MIDDLE_AFTER_LIGHT,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Thins text in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d1 = the same, thinned
;; Uses: a4
.proc LightenEdge
    and.w [PlainTextJob::LIGHT_MASK,a5],d1
    movea.w [PlainTextJob::EDGE_AFTER_LIGHT,a5],a4
    jmp [0,a3,a4.w]
.endproc

;; Slants text in one or two words a line: moves the line, and all after it, by a pixel to the right when the next bit
;; of <PlainTextJob::SKEW_MASK> is set.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a1 = the target's word; a3
;;   = <DrawOneWord>; a5 = <PlainTextJob>
;; Out: d1, d2, d4, a1 = the same for the line's new place; d0 = the next word's pixels, or nothing of use when the line
;;   has left its first word, as <PlainTextJob::LAST_MASK> is 0 then
;; Uses: a4
.proc SkewFirst
    rol [PlainTextJob::SKEW_MASK,a5]
    bcc GoOn
    swap d1
    move.w d0,d1
    lsr.l #1,d1
    swap d2
    move.w [PlainTextJob::LAST_MASK,a5],d2
    lsr.l #1,d2
    move.w d2,[PlainTextJob::LAST_MASK,a5]
    swap d2
    move.w d2,[PlainTextJob::FIRST_MASK,a5]
    beq LeavesWord

    ; How far the pixels move: by one more to the right, or by one less to the left.
    move.w [PlainTextJob::SHIFT,a5],d0
    bmi MovesLeft
    MoreRight:
    addq.w #1,d0
    SetShift:
    move.w d0,[PlainTextJob::SHIFT,a5]
    move.w d1,d0
    swap d1
    GoOn:
    movea.w [PlainTextJob::FIRST_AFTER_SKEW,a5],a4
    jmp [0,a3,a4.w]
    MovesLeft:
    tst.b d0
    beq Stays
    subq.w #1,d0
    bra SetShift
    Stays:
    clr.w d0
    bra MoreRight

    ; The line has left the first word: the second one becomes the first.
    LeavesWord:
    move.w d2,[PlainTextJob::LAST_MASK,a5]
    swap d2
    move.w d2,[PlainTextJob::FIRST_MASK,a5]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    move.w [a1],d4
    move.w #15,d0
    sub.w [PlainTextJob::SHIFT,a5],d0
    ori.w #MOVES_LEFT,d0
    move.w d0,[PlainTextJob::SHIFT,a5]
    bra GoOn
.endproc

;; Slants text in more than two words a line, after a line: moves the next ones by a pixel to the right when the next
;; bit of <PlainTextJob::SKEW_MASK> is clear. That is the opposite of <SkewFirst>, but comes a line later: with a
;; pattern whose bits take turns, the result is the same.
;; In: a1 = the target's next line; a5 = <PlainTextJob>; the rest as for <DrawWordsLeft>
;; Uses: d0-d2, a1
.proc SkewLine
    rol [PlainTextJob::SKEW_MASK,a5]
    bcc MoveLine
    tst.w [PlainTextJob::SHIFT,a5]
    bmi.w DrawWordsLeft
    bra.w DrawWordsRight
    MoveLine:
    ori #EXTEND_FLAG,ccr
    roxr [PlainTextJob::SHIFT_MASK,a5]
    move.w [PlainTextJob::LAST_MASK,a5],d0
    cmp.w #$FFFF,d0
    beq AddWord
    ori #EXTEND_FLAG,ccr
    roxr.w #1,d0
    move.w d0,[PlainTextJob::LAST_MASK,a5]
    TestShift:
    move.w [PlainTextJob::SHIFT,a5],d0
    tst.b d0
    bne MoveFirst
    move.w #FIRST_PIXEL,[PlainTextJob::SHIFT_MASK,a5]
    MoveFirst:
    move.w [PlainTextJob::FIRST_MASK,a5],d1
    lsr.w #1,d1
    beq LeavesWord
    move.w d1,[PlainTextJob::FIRST_MASK,a5]
    tst.w d0
    bmi MovesLeft
    addq.w #1,[PlainTextJob::SHIFT,a5]
    bra.w DrawWordsRight
    MovesLeft:
    tst.b d0
    beq Stays
    subq.w #1,[PlainTextJob::SHIFT,a5]
    bra.w DrawWordsLeft
    Stays:
    move.w #1,[PlainTextJob::SHIFT,a5]
    bra.w DrawWordsRight
    AddWord:
    addq.w #1,[PlainTextJob::MIDDLE_WORDS,a5]
    move.w #FIRST_PIXEL,[PlainTextJob::LAST_MASK,a5]
    bra TestShift

    ; The line has left the first word.
    LeavesWord:
    move.w #$FFFF,[PlainTextJob::FIRST_MASK,a5]
    subq.w #1,[PlainTextJob::MIDDLE_WORDS,a5]
    adda.w [PlainTextJob::TARGET_STEP,a5],a1
    move.w #15,d2
    sub.w d0,d2
    ori.w #MOVES_LEFT,d2
    move.w d2,[PlainTextJob::SHIFT,a5]
    bra.w DrawWordsLeft
.endproc

;; Turns the character by <TextAngle> into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = <PlainTextJob>, with the source; a6 =
;;   <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the turned character; a5 = the <PlainTextJob> with its source
;; Uses: d0-d7, a0-a2
.proc TurnText
    move.w [SourceX - ScreenPlanes,a6],d1
    move.w d1,d2
    andi.w #LAST_PIXEL,d2
    move.w d2,[PlainTextJob::SOURCE_BIT,a5]
    lsr.w #4,d1
    lsl.w #1,d1
    movea.l [PlainTextJob::SOURCE,a5],a0
    adda.w d1,a0
    move.w [TextWidth - ScreenPlanes,a6],[PlainTextJob::COLUMNS,a5]
    move.w [SourceY - ScreenPlanes,a6],d0
    move.w [TextHeight - ScreenPlanes,a6],d1
    move.w d1,[PlainTextJob::LINES,a5]
    move.w [PlainTextJob::SOURCE_BYTES,a5],d2
    bsr.w TakeBuffer

    ; At 90 and 180 degrees the character is taken from the picture's first line on, whatever <SourceY> is.
    move.w [TextAngle - ScreenPlanes,a6],d6
    cmpi.w #ANGLE_180,d6
    beq.w TurnTextBack

    ; At 90 and 270 degrees the character's lines become columns. For 270 degrees its first column becomes the first
    ; line, read from the last line up, and for 90 degrees the last line, read from the first line down.
    cmpi.w #ANGLE_90,d6
    beq GetTarget
    neg.w [PlainTextJob::SOURCE_BYTES,a5]
    subq.w #1,d1
    add.w d1,d0
    mulu d2,d0
    adda.l d0,a0
    GetTarget:
    move.w [TextHeight - ScreenPlanes,a6],d0
    lsr.w #4,d0
    add.w d0,d0
    addq.w #2,d0
    move.w d0,[PlainTextJob::TARGET_BYTES,a5]
    move.l a1,-[a7]
    cmpi.w #ANGLE_270,d6
    beq GetBits
    neg.w [PlainTextJob::TARGET_BYTES,a5]
    move.w [TextWidth - ScreenPlanes,a6],d1
    subq.w #1,d1
    mulu d1,d0
    adda.l d0,a1

    ; D3 is the bit of the column in hand, and D4 that of the target.
    GetBits:
    move.w [PlainTextJob::SOURCE_BIT,a5],d2
    move.w #FIRST_PIXEL,d3
    move.w d3,d4
    lsr.w d2,d3
    moveq #0,d0
    move.w [PlainTextJob::COLUMNS,a5],d2
    move.w [PlainTextJob::SOURCE_BYTES,a5],d6
    bra CountColumn
    TurnColumn:
    move.w [PlainTextJob::LINES,a5],d1
    movem.l d4/a0-a1,-[a7]
    bra CountPixel
    TurnPixel:
    move.w [a0],d7
    and.w d3,d7
    beq StepTargetBit
    or.w d4,d0
    StepTargetBit:
    ror.w #1,d4
    bcc StepLine
    move.w d0,[a1]
    addq.l #2,a1
    moveq #0,d0
    StepLine:
    adda.w d6,a0
    CountPixel:
    dbf d1,TurnPixel
    move.w d0,[a1]
    moveq #0,d0
    movem.l [a7]+,d4/a0-a1
    adda.w [PlainTextJob::TARGET_BYTES,a5],a1
    ror.w #1,d3
    bcc CountColumn
    addq.l #2,a0
    CountColumn:
    dbf d2,TurnColumn

    ; The width and the height have changed places.
    movea.l [a7]+,a1
    move.w [TextWidth - ScreenPlanes,a6],d0
    move.w [TextHeight - ScreenPlanes,a6],d1
    move.w d1,[PlainTextJob::COLUMNS,a5]
    move.w d1,[TextWidth - ScreenPlanes,a6]
    move.w d0,[PlainTextJob::LINES,a5]
    move.w d0,[TextHeight - ScreenPlanes,a6]
    move.w [PlainTextJob::SCALED_HEIGHT,a5],d0
    move.w [PlainTextJob::SCALED_WIDTH,a5],[PlainTextJob::SCALED_HEIGHT,a5]
    move.w d0,[PlainTextJob::SCALED_WIDTH,a5]
    move.w #1,[PlainTextJob::IS_ON_ITS_SIDE,a5]
    move.w [PlainTextJob::TARGET_BYTES,a5],d0
    cmpi.w #ANGLE_90,[TextAngle - ScreenPlanes,a6]
    bne SetBytes
    neg.w d0
    SetBytes:
    move.w d0,[PlainTextJob::SOURCE_BYTES,a5]
    ; It goes on in <UseTurned>.
.endproc

;; Makes a buffer the source, with the character at its start.
;; In: a1 = the buffer; a5 = <PlainTextJob>; a6 = <ScreenPlanes>
.proc UseTurned
    clr.w [SourceX - ScreenPlanes,a6]
    clr.w [SourceY - ScreenPlanes,a6]
    move.l a1,[PlainTextJob::SOURCE,a5]
    rts
.endproc

;; <TurnText> for 180 degrees: the lines come out from the last up, each from its last word back, and the bits of each
;; word are turned around.
;; In: a0 = the source's first word; a1 = the buffer; d1 = the lines; the rest as for <TurnText>
;; Uses: d0-d5, a0-a2
.proc TurnTextBack
    move.w [TextWidth - ScreenPlanes,a6],d0
    add.w [PlainTextJob::SOURCE_BIT,a5],d0
    subq.w #1,d0
    lsr.w #4,d0
    add.w d0,d0
    addq.w #2,d0
    move.w d0,[PlainTextJob::TARGET_BYTES,a5]
    move.w d0,d2
    lsr.w #1,d2
    subq.w #1,d2
    mulu d1,d0
    move.l a1,-[a7]
    adda.l d0,a1
    bra CountLine
    TurnLine:
    movea.l a0,a2
    move.w d2,d3
    TurnWord:
    move.w [a2]+,d0
    moveq #0,d5
    move.w #15,d4
    TurnBit:
    lsr.w #1,d0
    roxl.w #1,d5
    dbf d4,TurnBit
    move.w d5,-[a1]
    dbf d3,TurnWord
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a0
    CountLine:
    dbf d1,TurnLine
    move.w [PlainTextJob::TARGET_BYTES,a5],[PlainTextJob::SOURCE_BYTES,a5]
    movea.l [a7]+,a1
    move.l a1,[PlainTextJob::SOURCE,a5]

    ; The first column is where the word's unused bits have come to.
    move.w [SourceX - ScreenPlanes,a6],d0
    add.w [TextWidth - ScreenPlanes,a6],d0
    neg.w d0
    andi.w #LAST_PIXEL,d0
    move.w d0,[SourceX - ScreenPlanes,a6]
    clr.w [SourceY - ScreenPlanes,a6]
    rts
.endproc

;; Scales the character into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = <PlainTextJob>, with the source and
;;   <PlainTextJob::SCALED_HEIGHT>; a6 = <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the scaled character; a5 = the <PlainTextJob> with its source;
;;   ScaleSum = the next character's
;; Uses: d0-d7, a0-a3
.proc ScaleText
    move.w [SourceX - ScreenPlanes,a6],d0
    move.w d0,d4
    andi.w #LAST_PIXEL,d0
    move.w d0,[PlainTextJob::SOURCE_BIT,a5]
    lsr.w #4,d4
    add.w d4,d4
    move.w [SourceY - ScreenPlanes,a6],d0
    mulu [PlainTextJob::SOURCE_BYTES,a5],d0
    movea.l [PlainTextJob::SOURCE,a5],a0
    adda.w d4,a0
    adda.l d0,a0
    move.w [PlainTextJob::SOURCE_BIT,a5],d2
    move.w #FIRST_PIXEL,d3
    move.w d3,d4
    lsr.w d2,d3
    move.w [TextHeight - ScreenPlanes,a6],d2
    move.w [TextWidth - ScreenPlanes,a6],d1
    move.w d2,[PlainTextJob::LINES,a5]
    move.w d1,[PlainTextJob::COLUMNS,a5]
    bsr.w TakeBuffer

    ; A line's bytes, enough for twice the character's width.
    lsr.w #3,d1
    add.w d1,d1
    addq.w #2,d1
    move.w d1,[PlainTextJob::TARGET_BYTES,a5]
    movea.l a1,a3
    move.w [ScalesUp - ScreenPlanes,a6],d7
    roxr.l #1,d7 ; <ScalesUp>, as bit 31
    moveq #0,d7
    roxr.l #1,d7
    move.w [PlainTextJob::SOURCE_BYTES,a5],d7
    move.w [ScaleStep - ScreenPlanes,a6],d2
    move.w [PlainTextJob::LINES,a5],d5
    subq.w #1,d5
    move.w #FIRST_PIXEL - 1,d6

    ; To make the character smaller, a line is only taken when its fraction carries. To make it larger, each line is
    ; taken once, and once more when it carries.
    tst.l d7
    bmi MakeLarger
    MakeSmaller:
    add.w d2,d6
    bcc StepSource
    bsr ScalePlainRow
    StepSource:
    adda.w d7,a0
    dbf d5,MakeSmaller
    bra GetWidth
    MakeLarger:
    add.w d2,d6
    bcc ScaleOnce
    bsr ScalePlainRow
    ScaleOnce:
    bsr ScalePlainRow
    adda.w d7,a0
    dbf d5,MakeLarger

    ; The width that has come out.
    GetWidth:
    move.w [TextWidth - ScreenPlanes,a6],d2
    move.w [ScaleSum - ScreenPlanes,a6],d1
    move.w [ScaleStep - ScreenPlanes,a6],d0
    moveq #0,d3
    bra CountPixel
    Widen:
    add.w d0,d1
    bcc TestLarger
    addq.w #1,d3
    TestLarger:
    tst.l d7
    bpl CountPixel
    addq.w #1,d3
    CountPixel:
    dbf d2,Widen
    move.w d1,[ScaleSum - ScreenPlanes,a6]
    move.w d3,[TextWidth - ScreenPlanes,a6]
    move.w [PlainTextJob::SCALED_HEIGHT,a5],[TextHeight - ScreenPlanes,a6]
    move.w [PlainTextJob::TARGET_BYTES,a5],d1
    move.w d1,[PlainTextJob::SOURCE_BYTES,a5]
    movea.l [EffectBuffer - ScreenPlanes,a6],a1
    bra.w UseTurned
.endproc

;; <ScaleRow> for <ScaleText>. It takes what <ScaleRow> does, with <PlainTextJob::COLUMNS> in place of <TextWidth>, and
;; in A5 the <PlainTextJob>.
;; Out: a1 = the next line's place
;; Uses: d0, a2
.proc ScalePlainRow
    movem.l d3-d7/a0-a1,-[a7]
    moveq #0,d0
    move.w [PlainTextJob::COLUMNS,a5],d5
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
    moveq #0,d0
    bra StepBit
    HasPixel:
    add.w d2,d7
    bcc TestLarger
    or.w d4,d0
    ror.w #1,d4
    bcc TestLarger
    move.w d0,[a1]+
    moveq #0,d0
    TestLarger:
    tst.l d7
    bpl CountPixel
    or.w d4,d0
    StepBit:
    ror.w #1,d4
    bcc CountPixel
    move.w d0,[a1]+
    moveq #0,d0
    CountPixel:
    dbf d5,NextPixel
    move.w d0,[a1]
    movem.l [a7]+,d3-d7/a0-a1
    adda.w d1,a1
    rts
.endproc

;; Gives out the two halves of <EffectBuffer> by turns.
;; In: a5 = <PlainTextJob>; a6 = <ScreenPlanes>
;; Out: a1 = the half's address
.proc TakeBuffer
    move.w d7,-[a7]
    movea.l [EffectBuffer - ScreenPlanes,a6],a1
    move.w [PlainTextJob::BUFFER,a5],d7
    beq UseFirst
    adda.w d7,a1
    clr.w [PlainTextJob::BUFFER,a5]
    bra Return
    UseFirst:
    move.w [EffectBuffer2 - ScreenPlanes,a6],[PlainTextJob::BUFFER,a5]
    Return:
    move.w [a7]+,d7
    rts
.endproc

;; Replaces a character by its outline: a pixel is set when it isn't set in the character, but one of its eight
;; neighbors is. The outline replaces the character line by line, so the buffer's first line keeps what the line above
;; was.
;; In: a0 = the buffer: a line that is free and one for the outline, the character, and a line under it; a5 =
;;   <PlainTextJob>; a6 = <ScreenPlanes>; d7 = the bytes of a line; TextHeight = the lines of the outline
;; Uses: d0-d7, a0-a2
.proc OutlineText
    lea [0,a0,d7.w],a1
    lea [0,a1,d7.w],a2
    lsr.w #1,d7
    subq.w #1,d7
    move.w [TextHeight - ScreenPlanes,a6],d6
    bra.w CountLine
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
    adda.w [PlainTextJob::SOURCE_BYTES,a5],a2
    cmpi.w #1,d6
    bne CountLine
    movea.l a1,a2
    CountLine:
    dbf d6,OutlineLine
    rts
.endproc
