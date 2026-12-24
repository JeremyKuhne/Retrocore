; retrocore: style=strict
;; TOS: THE VDI'S FAST TEXT, PIXELS AND RECTANGLES
;;
;; Characters that can be drawn a byte at a time, single pixels, the search for the end of a color on a line, and filled
;; rectangles. Tos.asm describes the system as a whole.

;; The end of <DrawFastText> when the text isn't for it.
;; In: a7 = the stack, with A5 and the return address
;; Out: d0 = 0; a5 = what the stack had
.proc RefuseFastText
    movea.l [a7]+,a5
    moveq #0,d0
    rts
.endproc

;; Draws a text whose characters are 8 pixels wide and start at a byte. The caller has made sure that it has no effects,
;; isn't turned or scaled and starts at its place.
;; In: TextX, TextY, TextHeight = the text's left upper corner and its lines; IntegerInput = the characters, whose
;;   number <CallControl> has. How to draw is in <FontData>, <FontBytes>, <TextFront>, <WriteMode>, <Clips> and the four
;;   after it
;; Out: d0 = 1, or 0 when a part of the text may be cut off or it doesn't start at a byte: then nothing is drawn
;; Uses: d0-d7, a0-a4
.proc DrawFastText
    ; D0: the column. D1: the line. D2: the number of characters. D3: the height.
    move.l a5,-[a7]
    lea [TextX],a5
    move.w [a5]+,d0
    move.w d0,d2
    and.w #7,d2
    bne RefuseFastText
    move.w [a5],d1
    move.w [TextHeight - TextY,a5],d3
    movea.l [CallControl - TextY,a5],a0
    move.w [ControlArray::INPUT_WORDS,a0],d2
    lea [Clips - TextY,a5],a5
    tst.w [a5]+
    beq Draw
    move.w [a5]+,d5
    move.w [a5]+,d6
    move.w [a5]+,d7

    ; The text's last line and column must be two or more before those of the rectangle. Nearer to them it isn't drawn
    ; here, though it would fit.
    cmp.w d6,d1
    blt RefuseFastText
    move.w d1,d4
    add.w d3,d4
    cmp.w [a5],d4
    bge RefuseFastText
    cmp.w d5,d0
    blt RefuseFastText
    move.w d2,d4
    lsl.w #3,d4
    add.w d0,d4
    cmp.w d7,d4
    bge RefuseFastText
    Draw:
    lea [FontData],a5
    movea.l [DrawFastTextRoutine - FontData,a5],a4
    jmp [a4]
.endproc

;; <DrawFastText> with the blitter, which takes the pictures from the font a byte wide.
;; In: a5 = <FontData>; a7 = the stack, with A5 and the return address; d0 = the column; d1 = the line; d2 = the number
;;   of characters; d3 = the height
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
.proc BlitFastText
    ; D1: the character's address on the screen. D4: <WriteMode>. D5: the planes less 1. D6: the color.
    lea [BlitterControl & BUS_LINES],a4
    movea.l [a5]+,a0
    move.w [a5],[BlitterSourceSkip - BlitterControl,a4]
    move.w [FormBytes - FontBytes,a5],d7
    move.w d7,[BlitterTargetSkip - BlitterControl,a4]
    muls [LineBytes - FontBytes,a5],d1
    movea.l [IntegerInput - FontBytes,a5],a2
    move.w [WriteMode - FontBytes,a5],d4
    move.w [ScreenPlanes - FontBytes,a5],d5
    subq.w #1,d5
    move.b [FastColumnShifts,pc,d5.w],d7

    ; The address of a byte: the column in 16 pixels gives the word, and what is left the byte in it, in the extend
    ; flag.
    move.w d0,d6
    and.w #~LAST_PIXEL & $FFFF,d0
    asr.w d7,d0
    lsr.w #4,d6
    ext.l d0
    addx.l d0,d1
    add.l [_v_bas_ad],d1
    move.w [TextFront - FontBytes,a5],d6
    move.w #1,[BlitterColumns - BlitterControl,a4]
    move.w #BLITTER_SOURCE << 8,[BlitterInput - BlitterControl,a4]
    bra.w BlitFastCharacters::Count
.endproc

;; <ColumnShifts> again, for 1 to 4 planes.
FastColumnShifts:
    .byte $03, $02, 0, $01

;; Nothing uses these.
UnusedShifts:
    .byte 0, 0, 0, 0, 0, $08

;; The rules (<LogicRules>) for fast text, two for each of <WriteModes>: for a plane whose bit of the text's color is 0,
;; and for one with 1. The background has the color 0.
FastTextRules:
    .byte LogicRules::CLEAR, LogicRules::COPY, LogicRules::ERASE, LogicRules::OR
    .byte LogicRules::XOR, LogicRules::XOR, LogicRules::AND, LogicRules::OR_INVERTED

;; What to write of a word at the target, for the source's and the target's place: both in left bytes, the target in a
;; right one, the source in a right one, and both.
FastTextMasks:
    .dbyt $FF00, $00FF, $FF00, $00FF

;; <BlitterSourceStep> for the same: a source in a right byte moves to the left, which takes a negative step.
FastTextSteps:
    .dbyt 0, 0, -1 & $FFFF, 0

;; The control word for the same, and how far the pixels move.
FastTextControls:
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS, BLITTER_GO | BLITTER_KEEPS_BUS | 8
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS | 8, BLITTER_GO | BLITTER_KEEPS_BUS

;; Draws the characters. It starts at `BlitFastCharacters::Count`.
;; In: a0 = the font's picture; a2 = the characters, words; a4 = <BlitterControl>; a7 = the stack, with A5 and the
;;   return address; d1 = the address on the screen; d2 = the number of characters; d3 = the height; d4 = <WriteMode>;
;;   d5 = the planes less 1; d6 = the color
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d1, d2, d7, a1-a3
.proc BlitFastCharacters
    move.l a0,d0
    add.w [a2]+,d0
    movea.l d0,a3

    ; Whether the source and the target are in right bytes chooses the masks, the step and the control word.
    and.w #1,d0
    move.w d1,d7
    lsr.w #1,d7
    addx.w d0,d0
    add.w d0,d0
    move.w [FastTextMasks,pc,d0.w],[BlitterFirstMask - BlitterControl,a4]
    move.w [FastTextSteps,pc,d0.w],[BlitterSourceStep - BlitterControl,a4]
    movea.w [FastTextControls,pc,d0.w],a5
    move.w d5,d0
    move.w d6,d7
    movea.l d1,a1
    NextPlane:
    move.l a3,[BlitterSource - BlitterControl,a4]
    move.l a1,[BlitterTarget - BlitterControl,a4]
    move.w d3,[BlitterLines - BlitterControl,a4]
    lsr.w #1,d7
    addx.w d4,d4
    move.b [FastTextRules,pc,d4.w],[BlitterRule - BlitterControl,a4]
    lsr.w #1,d4
    move.w a5,[a4]
    addq.l #2,a1
    Wait:
    tst.w [a4]
    bmi Wait
    dbf d0,NextPlane

    ; The next character's byte: the word's other one, or the first after all planes of this word.
    addq.l #1,d1
    btst #0,d1
    bne Count
    move.l a1,d1
    subq.l #1,d1
    Count:
    dbf d2,BlitFastCharacters
    moveq #1,d0
    movea.l [a7]+,a5
    rts
.endproc

;; Calls GEMDOS for compiled code: the call's number and arguments are where they would be for the trap, and only the
;; return address has to go.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
;; Uses: d0-d2, a0-a2
.proc CallGemdosFromC
    move.l [a7]+,[VdiReturn]
    trap #1
    move.l [VdiReturn],-[a7]
    rts
.endproc

;; Exchanges the bytes in each word of a font's picture.
;; In: FontData = the picture's address; FontBytes = the bytes across it; TextHeight = its lines
;; Uses: d0, d1, a0
.proc SwapFontBytes
    move.w [FontBytes],d0
    mulu [TextHeight],d0
    lsr.w #1,d0
    subq.w #1,d0
    movea.l [FontData],a0
    NextWord:
    move.w [a0],d1
    ror.w #8,d1
    move.w d1,[a0]+
    dbf d0,NextWord
    rts
.endproc

;; The line-A routine 1: draws a pixel.
;; In: PointInput = the address of its place; IntegerInput = that of its color
;; Uses: d0-d3, a0, a1
.proc PutPixel
    movea.l [PointInput],a0
    move.w [a0],d0
    move.w [2,a0],d1
    bsr.w GetPixelPlace
    movea.l [_v_bas_ad],a1
    adda.l d1,a1
    eori.w #$F,d0
    clr.w d1
    bset d0,d1
    move.w d1,d0
    not.w d0
    move.w [ScreenPlanes],d2
    subq.w #1,d2
    movea.l [IntegerInput],a0
    move.w [a0],d3
    NextPlane:
    ror.w #1,d3
    bcc ClearPixel
    or.w d1,[a1]+
    dbf d2,NextPlane
    rts
    ClearPixel:
    and.w d0,[a1]+
    dbf d2,NextPlane
    rts
.endproc

;; The line-A routine 2: answers with a pixel's color.
;; In: PointInput = the address of its place
;; Out: d0 = the color
;; Uses: d1-d3, a0
.proc GetPixel
    movea.l [PointInput],a0
    move.w [a0]+,d0
    move.w [a0],d1
    bsr.w GetPixelPlace
    movea.l [_v_bas_ad],a0
    adda.l d1,a0
    eori.w #$F,d0
    clr.w d1
    bset d0,d1

    ; From the last plane to the first, a bit for each.
    move.w [ScreenPlanes],d2
    move.w d2,d0
    add.w d0,d0
    subq.w #1,d2
    adda.w d0,a0
    moveq #0,d0
    NextPlane:
    move.w -[a0],d3
    and.w d1,d3
    sne d3
    add.b d3,d3
    addx.w d0,d0
    dbf d2,NextPlane
    rts
.endproc

;; <DrawPatternRow> for compiled code.
;; In: a7 = the stack, with the return address, and the first column, the last and the line, words
;; Uses: d0-d7, a0-a5
.proc FillRow
    .enum Frame
        FIRST = 4
        LAST = 6
        LINE = 8
    .endenum
    movem.w [Frame::FIRST,a7],d4-d6
    exg d5,d6
    lea [ScreenPlanes],a4
    bra.w DrawPatternRow
.endproc

;; Looks along a line from a pixel to both sides for the last pixels of the same color, for the contour fill. The search
;; ends at the rectangle to draw in at the latest.
;; In: a7 = the stack, with the return address, the column and the line, words, and the addresses of two words for the
;;   first column and the last
;; Out: d0 = 1 when the color is one to fill, by <FillsOneColor> and <FillLimit>, else 0; also 0 for a line outside of
;;   the rectangle, for which the words aren't written; d2 = the color, but not for such a line
;; Uses: d1-d7, a0-a5
.proc SeekEnds
    .enum Frame
        COLUMN = 4
        LINE = 6
        FOR_LEFT = 8
        FOR_RIGHT = $C
    .endenum
    ; A0: the pixel's bit. A1: the planes less 1. A2: the pixel's word in plane 0. A3: the bytes from a word to the next
    ; of the same plane. D7: the column in hand.
    move.w [Frame::LINE,a7],d1
    cmp.w [ClipTop],d1
    bmi.w IsOutside
    cmp.w [ClipBottom],d1
    bgt.w IsOutside
    movea.l [_v_bas_ad],a5
    move.w [ScreenPlanes],d3
    movea.w d3,a3
    adda.w a3,a3
    subq.w #1,d3
    move.w [Frame::COLUMN,a7],d0
    bsr.w GetPixelPlace
    adda.l d1,a5
    eori.w #$F,d0
    clr.w d1
    bset d0,d1
    move.w d1,d0
    movea.w d1,a0
    movea.w d3,a1
    movea.l a5,a2
    adda.w a3,a5
    moveq #0,d1
    GetPlane:
    move.w -[a5],d4
    and.w d0,d4
    sne d4
    add.b d4,d4
    addx.w d1,d1
    dbf d3,GetPlane
    move.w a1,d3
    move.w [Frame::COLUMN,a7],d7
    move.w [ClipRight],d6
    move.w d1,d2
    GoRight:
    cmp.w d1,d2
    bne HasRight
    cmp.w d6,d7
    bgt HasRight
    moveq #0,d1
    addq.w #1,d7
    ror.w #1,d0
    bcc GetRight
    adda.w a3,a5
    GetRight:
    adda.w a3,a5
    GetRightPlane:
    move.w -[a5],d4
    and.w d0,d4
    sne d4
    add.b d4,d4
    addx.w d1,d1
    dbf d3,GetRightPlane
    move.w a1,d3
    bra GoRight
    HasRight:
    movea.l a2,a5
    movea.l [Frame::FOR_RIGHT,a7],a4
    subq.w #1,d7
    move.w d7,[a4]
    move.w [Frame::COLUMN,a7],d7
    move.w [ClipLeft],d6
    move.w a0,d0
    move.w d2,d1
    GoLeft:
    cmp.w d1,d2
    bne HasLeft
    cmp.w d6,d7
    blt HasLeft
    moveq #0,d1
    subq.w #1,d7
    rol.w #1,d0
    bcs GetLeftPlane
    GetLeft:
    adda.w a3,a5
    GetLeftPlane:
    move.w -[a5],d4
    and.w d0,d4
    sne d4
    add.b d4,d4
    addx.w d1,d1
    dbf d3,GetLeftPlane
    move.w a1,d3
    bra GoLeft
    HasLeft:
    addq.w #1,d7
    movea.l [Frame::FOR_LEFT,a7],a4
    move.w d7,[a4]

    ; With <FillsOneColor> 0 the color <FillLimit> ends the fill, and with 1 any other does. The last instruction
    ; changes nothing.
    move.w [FillsOneColor],d0
    cmp.w [FillLimit],d2
    beq Answer
    eori.w #1,d0
    Answer:
    eori.w #0,d0
    rts
    IsOutside:
    moveq #0,d0
    rts
.endproc

;; The end of <DrawRectangle> when nothing of it is to be drawn: writes the corners to <X1> and what follows. Some of
;; their sides may already be cut.
;; In: a0 = <X1>; d4, d5, d6, d7 = the values for <X1>, <Y1>, <X2> and <Y2>
.proc RefuseRectangle
    movem.w d4-d7,[a0]
    rts
.endproc

;; The line-A routine 5: fills a rectangle with a pattern. The part of it in the rectangle to draw in is put into <X1>
;; and what follows.
;; In: X1, Y1, X2, Y2 = the left upper and the right lower corner; PatternPlace = the pattern, with <PatternMask> and
;;   <PatternPlanes>. How to draw is in <WriteMode>, <ColorBit0> and on, <Clips> and the four after it
;; Uses: d0-d7, a0-a5
.proc DrawRectangle
    ; D4 to D7: the columns and lines of the two corners.
    lea [ScreenPlanes],a2
    lea [X1 - ScreenPlanes,a2],a0
    movem.w [a0],d4-d7
    lea [Clips - ScreenPlanes,a2],a1
    tst.w [a1]+
    beq GetWords
    movem.w [a1],d0-d3
    cmp.w d0,d4
    bge TestIt
    cmp.w d0,d6
    blt RefuseRectangle
    move.w d0,d4
    TestIt:
    cmp.w d2,d6
    ble TestIt2
    cmp.w d2,d4
    bgt RefuseRectangle
    move.w d2,d6
    TestIt2:
    cmp.w d1,d5
    bge TestIt3
    cmp.w d1,d7
    blt RefuseRectangle
    move.w d1,d5
    TestIt3:
    cmp.w d3,d7
    ble KeepPart
    cmp.w d3,d5
    bgt RefuseRectangle
    move.w d3,d7
    KeepPart:
    movem.w d4-d7,[a0]

    ; The words that the lines cover, and the bits to draw in the first and the last. With one word D4 has them all.
    GetWords:
    move.w d4,d0
    asr.w #4,d0
    move.w d6,d1
    asr.w #4,d1
    lea [PixelsFrom],a1
    moveq #15,d2
    and.w d2,d4
    add.w d4,d4
    move.w [0,a1,d4.w],d4
    and.w d2,d6
    add.w d6,d6
    move.w [2,a1,d6.w],d6
    not.w d6
    sub.w d0,d1
    bne Fill
    and.w d6,d4
    Fill:
    movea.l [DrawRectangleRoutine],a5
    jmp [a5]
.endproc

;; <DrawRectangle> with the blitter.
;; In: a2 = <ScreenPlanes>; d0 = the number of the first word of a line; d1 = the words less 1; d4 = the bits to draw in
;;   the first word; d6 = the bits to draw in the last; d5 = the first line; d7 = the last line
;; Uses: d0-d7, a0-a5
.proc BlitRectangle
    ; A0: the pattern. A1: the first word on the screen. A3: <ColorBit0>. A4: the rules for <WriteMode>, two for each.
    ; D6: the planes less 1. D7: the lines.
    lea [BlitterControl & BUS_LINES],a5
    clr.w [BlitterSourceStep - BlitterControl,a5]
    lea [BlitterFirstMask - BlitterControl,a5],a4
    move.w d4,[a4]+
    move.w #$FFFF,[a4]+
    move.w d6,[a4]+
    move.w d5,d4
    sub.w d5,d7
    addq.w #1,d7
    movea.l [_v_bas_ad],a1
    muls [LineBytes - ScreenPlanes,a2],d5
    adda.l d5,a1
    move.w [0,a2],d3
    move.w d3,d6
    subq.w #1,d6
    add.w d3,d3
    move.w d3,[a4]+
    muls d3,d0
    adda.l d0,a1
    move.w [FormBytes - ScreenPlanes,a2],d2
    mulu d1,d3
    sub.w d3,d2
    move.w d2,[a4]+
    addq.w #1,d1
    move.w d1,[BlitterColumns - BlitterControl,a5]
    lea [HalftoneRules],a4
    move.w [WriteMode - ScreenPlanes,a2],d0
    add.w d0,d0
    add.w d0,d0
    adda.w d0,a4
    lea [ColorBit0 - ScreenPlanes,a2],a3
    movea.l [PatternPlace - ScreenPlanes,a2],a0

    ; When the pattern repeats within 16 lines, the blitter's halftone can have all of it, and it draws the rectangle at
    ; once.
    move.w [PatternMask - ScreenPlanes,a2],d0
    moveq #15,d3
    cmp.w d3,d0
    bhi.w FillByLine
    move.w #SHORT_PATTERNS,d1
    btst d0,d1
    beq.w FillByLine

    ; The halftone starts at the line's place in the pattern.
    and.w d3,d4
    lsl.w #8,d4
    or.w #BLITTER_GO,d4
    tst.w [PatternPlanes - ScreenPlanes,a2]
    bne TestWordsForPlanes
    clr.w d1
    add.w d0,d0
    lea [BlitterHalftone - BlitterControl,a5],a2
    SetHalftone:
    move.w [0,a0,d1.w],[a2]+
    addq.w #2,d1
    and.w d0,d1
    dbf d3,SetHalftone
    moveq #2,d1
    NextPlane:
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d7,[BlitterLines - BlitterControl,a5]
    tst.w [a3]+
    sne d0
    and.w d1,d0
    move.w [0,a4,d0.w],[BlitterInput - BlitterControl,a5]
    move.w d4,[a5]
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d5
    Wait:
    bset d5,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    addq.l #2,a1
    dbf d6,NextPlane
    rts
    TestWordsForPlanes:
    cmp.w #15,d0
    bne FillByLine

    ; A pattern with 16 words for each plane.
    moveq #2,d1
    NextPlaneOfPattern:
    lea [BlitterHalftone - BlitterControl,a5],a2
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l [a0]+,[a2]+
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d7,[BlitterLines - BlitterControl,a5]
    tst.w [a3]+
    sne d0
    and.w d1,d0
    move.w [0,a4,d0.w],[BlitterInput - BlitterControl,a5]
    move.w d4,[a5]
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d5
    WaitForPlane:
    bset d5,[a5]
    nop
    bne WaitForPlane
    .else
    WaitForPlane:
    tas [a5]
    nop
    bmi WaitForPlane
    .endif
    addq.l #2,a1
    dbf d6,NextPlaneOfPattern
    rts

    ; Any other pattern, line by line, with a halftone of one word. A short pattern with words for each plane always
    ; starts with its first line, as D4 has the control word by now. The place in the pattern isn't set back for the
    ; next plane: unless the lines are a multiple of the pattern's, the planes don't fit together.
    FillByLine:
    and.w d0,d4
    add.w d0,d0
    add.w d4,d4
    subq.w #1,d7
    move.w d7,d5
    move.w #BLITTER_GO,d1
    tst.w [PatternPlanes - ScreenPlanes,a2]
    sne d3
    and.w #32,d3
    lea [BlitterHalftone - BlitterControl,a5],a2
    NextPlaneByLine:
    move.l a1,[BlitterTarget - BlitterControl,a5]
    tst.w [a3]+
    sne d2
    and.w #2,d2
    move.w [0,a4,d2.w],[BlitterInput - BlitterControl,a5]
    NextLine:
    move.w #1,[BlitterLines - BlitterControl,a5]
    move.w [0,a0,d4.w],[a2]
    addq.w #2,d4
    cmp.w d0,d4
    ble DrawLine
    clr.w d4
    DrawLine:
    move.w d1,[a5]
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d2
    WaitForLine:
    bset d2,[a5]
    nop
    bne WaitForLine
    .else
    WaitForLine:
    tas [a5]
    nop
    bmi WaitForLine
    .endif
    dbf d7,NextLine
    move.w d5,d7
    adda.w d3,a0
    addq.l #2,a1
    dbf d6,NextPlaneByLine
    rts

.endproc
