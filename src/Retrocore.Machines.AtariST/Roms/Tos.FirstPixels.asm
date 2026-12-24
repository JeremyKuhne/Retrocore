; retrocore: style=strict
;; TOS 1.00: THE VDI'S FAST TEXT, PIXELS AND RECTANGLES
;;
;; Characters that can be drawn a byte at a time, single pixels, the search for the end of a color on a line, and filled
;; rectangles, as TOS 1.00 has them. Tos.Pixels.asm has the later versions.

;; Draws a text whose characters are 8 pixels wide and start at a byte. The caller has made sure that it has no effects,
;; isn't turned or scaled and starts at its place.
;; In: TextX, TextY, TextHeight = the text's left upper corner and its lines; IntegerInput = the characters, whose
;;   number <CallControl> has. How to draw is in <FontData>, <FontBytes>, <TextFront>, <WriteMode>, <Clips> and the four
;;   after it
;; Out: d0 = 1, or 0 when a part of the text may be cut off or it doesn't start at a byte: then nothing is drawn
;; Uses: d0-d7, a0-a5
.proc DrawFastText
    ; D0: the column. D1: the line. D2: the number of characters. D3: the height.
    move.w [TextX],d0
    move.w [TextY],d1
    move.w [TextHeight],d3
    move.w d0,d2
    andi.w #7,d2
    beq IsAtByte
    IsNotForThis:
    moveq #0,d0
    rts
    IsAtByte:
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_WORDS,a0],d2
    tst.w [Clips]
    beq Draw
    cmp.w [ClipTop],d1

    ; The text's last line and column must be two or more before those of the rectangle. Nearer to them it isn't drawn
    ; here, though it would fit.
    blt IsNotForThis
    move.w d1,d4
    add.w d3,d4
    cmp.w [ClipBottom],d4
    bge IsNotForThis
    cmp.w [ClipLeft],d0
    blt IsNotForThis
    move.w d2,d4
    lsl.w #3,d4
    add.w d0,d4
    cmp.w [ClipRight],d4
    bge IsNotForThis

    ; Characters start at a word's left byte or at its right one. <GetPixelPlace> has left the pixel's number in the
    ; word in D0.
    Draw:
    move.l a6,-[a7]
    jsr [GetPixelPlace]
    tst.w d0
    beq GetStart
    addq.w #1,d1
    GetStart:
    movea.l [_v_bas_ad],a1
    adda.w d1,a1

    ; A2: the characters. A1: the first one's byte in plane 0. D0 and D1: the bytes from a line to the next in the font
    ; and on the screen.
    movea.l [FontData],a0
    movea.l [IntegerInput],a2
    move.w [FontBytes],d0
    move.w [FormBytes],d1
    move.w [WriteMode],d4
    lsl.w #1,d4
    lea [CopyByte],a4
    bra CountCharacter

    ; D6: the bits of the text's color, the lowest first. D5: the planes.
    NextCharacter:
    move.l a1,-[a7]
    move.w [a2]+,d5
    lea [0,a0,d5.w],a3
    move.w [TextFront],d6
    move.w [ScreenPlanes],d5
    bra CountPlane
    NextPlane:
    move.w d4,d7
    ror.w #1,d6
    bcc CallRoutine
    ori.w #8,d7
    CallRoutine:
    move.w [FastTextRoutines,pc,d7.w],d7
    jsr [0,a4,d7.w]
    addq.w #2,a1
    CountPlane:
    dbf d5,NextPlane

    ; The next character's byte: the word's other one, or the first after all planes of this word.
    movea.l [a7]+,a1
    addq.w #1,a1
    move.l a1,d7
    andi.w #1,d7
    bne CountCharacter
    move.w [ScreenPlanes],d7
    subq.w #1,d7
    lsl.w #1,d7
    adda.w d7,a1
    CountCharacter:
    dbf d2,NextCharacter
    moveq #1,d0
    movea.l [a7]+,a6
    rts
.endproc

;; The routine for a plane whose bit of the text's color is 0, for each of <WriteModes>, and then those for a bit that
;; is 1, as distances from <CopyByte>.
FastTextRoutines:
    .dbyt ClearByte - CopyByte, EraseByte - CopyByte, InvertByte - CopyByte, AndByte - CopyByte
    .dbyt CopyByte - CopyByte, OrByte - CopyByte, InvertByte - CopyByte, OrInvertedByte - CopyByte

;; Copies a character to a plane.
;; In: a3 = the character in the font's picture; a1 = its first byte on the screen; d0 = the bytes to the next line in
;;   the font; d1 = those on the screen; d3 = the lines
;; Uses: d7, a5, a6
.proc CopyByte
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    rts
.endproc

;; Clears a character's place in a plane. It is given what <CopyByte> is.
;; Uses: d7, a5
.proc ClearByte
    movea.l a1,a5
    move.w d3,d7
    bra Count
    NextLine:
    clr.b [a5]
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    rts
.endproc

;; Clears the character's pixels in a plane. It is given what <CopyByte> is.
;; Uses: d7, a5, a6
.proc EraseByte
    swap d2
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],d2
    not.b d2
    and.b d2,[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    swap d2
    rts
.endproc

;; Sets the character's pixels in a plane. It is given what <CopyByte> is.
;; Uses: d7, a5, a6
.proc OrByte
    swap d2
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],d2
    or.b d2,[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    swap d2
    rts
.endproc

;; Clears the pixels in a plane that the character doesn't have. It is given what <CopyByte> is.
;; Uses: d7, a5, a6
.proc AndByte
    swap d2
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],d2
    and.b d2,[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    swap d2
    rts
.endproc

;; Sets the pixels in a plane that the character doesn't have. It is given what <CopyByte> is.
;; Uses: d7, a5, a6
.proc OrInvertedByte
    swap d2
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],d2
    not.b d2
    or.b d2,[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    swap d2
    rts
.endproc

;; Inverts the character's pixels in a plane. It is given what <CopyByte> is.
;; Uses: d7, a5, a6
.proc InvertByte
    swap d2
    movea.l a1,a5
    movea.l a3,a6
    move.w d3,d7
    bra Count
    NextLine:
    move.b [a6],d2
    eor.b d2,[a5]
    adda.w d0,a6
    adda.w d1,a5
    Count:
    dbf d7,NextLine
    swap d2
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
    adda.w d1,a1
    add.w d0,d0
    lea [PixelBits],a0
    move.w [0,a0,d0.w],d0
    move.w d0,d1
    not.w d1
    move.w [ScreenPlanes],d2
    subq.w #1,d2
    movea.l [IntegerInput],a0
    move.w [a0],d3
    NextPlane:
    ror.w #1,d3
    bcc ClearPixel
    or.w d0,[a1]+
    dbf d2,NextPlane
    rts
    ClearPixel:
    and.w d1,[a1]+
    dbf d2,NextPlane
    rts
.endproc

;; The line-A routine 2: answers with a pixel's color.
;; In: PointInput = the address of its place
;; Out: d0 = the color
;; Uses: d1-d3, a0, a1
.proc GetPixel
    movea.l [PointInput],a0
    move.w [a0]+,d0
    move.w [a0],d1
    bsr.w GetPixelPlace
    movea.l [_v_bas_ad],a0
    adda.w d1,a0
    add.w d0,d0
    lea [PixelBits],a1
    move.w [0,a1,d0.w],d1
    move.w [ScreenPlanes],d2
    move.w d2,d0
    add.w d0,d0
    subq.w #1,d2
    adda.w d0,a0
    moveq #0,d0
    bra TestPlane
    NextPlane:
    asl.w #1,d0
    TestPlane:
    move.w -[a0],d3
    and.w d1,d3
    beq Count
    or.w #1,d0
    Count:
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
    movea.l [_v_bas_ad],a5
    lea [ColorBit0],a4
    movea.w [ScreenPlanes],a3
    move.w a3,d3
    adda.w a3,a3
    subq.w #1,d3
    move.w [Frame::FIRST,a7],d0
    move.w d0,d4
    move.w [Frame::LINE,a7],d1
    move.w d1,d5
    bsr.w GetPixelPlace
    adda.w d1,a5
    move.w [Frame::LAST,a7],d2
    and.w [PatternMask],d5
    asl.w #1,d5
    movea.l [PatternPlace],a0
    adda.w d5,a0
    suba.w a1,a1
    tst.w [PatternPlanes]
    beq.w DrawPatternRow
    movea.w #32,a1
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
    ; A0: the pixel's bit. A1: the planes less 1. A2: the word in hand, in plane 0. A3: the bytes from a word to the
    ; next of the same plane. D7: the column in hand.
    move.w [Frame::LINE,a7],d1
    cmp.w [ClipTop],d1
    bmi.w IsOutside
    cmp.w [ClipBottom],d1
    bgt.w IsOutside
    movea.l [_v_bas_ad],a5
    movea.w [ScreenPlanes],a3
    move.w a3,d3
    adda.w a3,a3
    subq.w #1,d3
    move.w [Frame::COLUMN,a7],d0
    bsr.w GetPixelPlace
    adda.w d1,a5
    add.w d0,d0
    lea [PixelBits],a4
    move.w [0,a4,d0.w],d0
    movea.w d0,a0
    moveq #0,d1
    movea.w d3,a1
    movea.l a5,a2
    adda.w a3,a5
    bra GetPlane
    NextPlane:
    asl.w #1,d1
    GetPlane:
    move.w -[a5],d4
    and.w d0,d4
    beq CountPlane
    or.w #1,d1
    CountPlane:
    dbf d3,NextPlane
    movea.l a2,a5
    move.w a1,d3
    move.w [Frame::COLUMN,a7],d7
    move.w [ClipRight],d6
    move.l a5,-[a7]
    move.w d1,d2
    bra TestRight
    GoRight:
    cmp.w d1,d2
    bne HasRight
    TestRight:
    cmp.w d6,d7
    bgt HasRight
    addq.w #1,d7
    ror.w #1,d0
    bcc GetRight
    adda.w a3,a5
    GetRight:
    movea.l a5,a2
    moveq #0,d1
    adda.w a3,a5
    bra GetRightPlane
    NextRightPlane:
    asl.w #1,d1
    GetRightPlane:
    move.w -[a5],d4
    and.w d0,d4
    beq CountRightPlane
    or.w #1,d1
    CountRightPlane:
    dbf d3,NextRightPlane
    movea.l a2,a5
    move.w a1,d3
    bra GoRight
    HasRight:
    movea.l [a7]+,a5
    adda.w a3,a5
    subq.w #1,d7
    movea.l [Frame::FOR_RIGHT,a7],a4
    move.w d7,[a4]
    movea.l a5,a2
    move.w [Frame::COLUMN,a7],d7
    move.w [ClipLeft],d6
    move.w a0,d0
    bra TestLeft
    GoLeft:
    cmp.w d1,d2
    bne HasLeft
    TestLeft:
    cmp.w d6,d7
    bmi HasLeft
    subq.w #1,d7
    rol.w #1,d0
    bcc GetLeft
    suba.w a3,a5
    GetLeft:
    movea.l a5,a2
    moveq #0,d1
    bra GetLeftPlane
    NextLeftPlane:
    asl.w #1,d1
    GetLeftPlane:
    move.w -[a5],d4
    and.w d0,d4
    beq CountLeftPlane
    or.w #1,d1
    CountLeftPlane:
    dbf d3,NextLeftPlane
    movea.l a2,a5
    move.w a1,d3
    bra GoLeft
    HasLeft:
    addq.w #1,d7
    movea.l [Frame::FOR_LEFT,a7],a4
    move.w d7,[a4]

    ; With <FillsOneColor> 0 the color <FillLimit> ends the fill, and with 1 any other does. The instruction at `Answer`
    ; changes nothing.
    cmp.w [FillLimit],d2
    beq IsLimit
    move.w [FillsOneColor],d0
    eori.w #1,d0
    rts
    IsLimit:
    move.w [FillsOneColor],d0
    Answer:
    eori.w #0,d0
    rts
    IsOutside:
    moveq #0,d0
    rts
.endproc

;; The end of <DrawRectangle> when nothing of it is to be drawn. Some of its sides may already be cut.
DrawNoRectangle:
    rts

;; The line-A routine 5: fills a rectangle with a pattern, line by line. The part of it in the rectangle to draw in is
;; put into <X1> and what follows.
;; In: X1, Y1, X2, Y2 = the left upper and the right lower corner; PatternPlace = the pattern, with <PatternMask> and
;;   <PatternPlanes>. How to draw is in <WriteMode>, <ColorBit0> and on, <Clips> and the four after it
;; Uses: d0-d7, a0-a5
.proc DrawRectangle
    .enum Frame
        LOCALS = -6
        PATTERN_WORD = -6
        PATTERN_LINE = -2
    .endenum
    tst.w [Clips]
    beq Draw
    move.w [ClipLeft],d0
    move.w [X1],d1
    move.w [X2],d2
    cmp.w d0,d1
    bge TestRight
    cmp.w d0,d2
    blt DrawNoRectangle
    move.w d0,[X1]
    TestRight:
    move.w [ClipRight],d0
    cmp.w d0,d2
    ble TestTop
    cmp.w d0,d1
    bgt DrawNoRectangle
    move.w d0,[X2]
    TestTop:
    move.w [ClipTop],d0
    move.w [Y1],d1
    move.w [Y2],d2
    cmp.w d0,d1
    bge TestBottom
    cmp.w d0,d2
    blt DrawNoRectangle
    move.w d0,[Y1]
    TestBottom:
    move.w [ClipBottom],d0
    cmp.w d0,d2
    ble Draw
    cmp.w d0,d1
    bgt DrawNoRectangle
    move.w d0,[Y2]
    Draw:
    link a6,#Frame::LOCALS
    movea.l [_v_bas_ad],a5
    lea [ColorBit0],a4
    movea.w [ScreenPlanes],a3
    move.w a3,d3
    adda.w a3,a3
    subq.w #1,d3
    move.w [X1],d0
    move.w d0,d4
    move.w [Y1],d1
    move.w d1,d5
    bsr.w GetPixelPlace
    adda.w d1,a5
    move.w [X2],d2
    move.w [Y2],d6
    sub.w d5,d6
    and.w [PatternMask],d5
    move.w d5,[Frame::PATTERN_LINE,a6]
    asl.w #1,d5
    movea.l [PatternPlace],a0
    adda.w d5,a0
    move.l a0,[Frame::PATTERN_WORD,a6]

    ; D0 and D7: the bits to keep in the first word and in the last. D2: the words between the two.
    lea [PixelsFrom],a2
    asl.w #1,d0
    move.w [0,a2,d0.w],d0
    not.w d0
    move.w d2,d7
    and.w #$F,d7
    asl.w #1,d7
    move.w [2,a2,d7.w],d7
    moveq #4,d5
    asr.w d5,d4
    asr.w d5,d2
    sub.w d4,d2
    subq.w #1,d2
    bpl ChooseRoutine

    ; The line has a single word, and all is kept in the last one.
    addq.w #1,d2
    or.w d7,d0
    moveq #-1,d7

    ; The routine for a line, by <WriteMode>.
    ChooseRoutine:
    move.w [WriteMode],d5
    asl.w #2,d5
    lea [RowRoutines],a2
    movea.l [0,a2,d5.w],a2
    suba.w a1,a1
    tst.w [PatternPlanes]
    beq NextLine
    movea.w #32,a1

    ; The pattern starts again after its last line.
    NextLine:
    movem.l a4-a5,-[a7]
    move.w d3,-[a7]
    jsr [a2]
    addq.w #1,[Frame::PATTERN_LINE,a6]
    addq.l #2,[Frame::PATTERN_WORD,a6]
    movea.w [Frame::PATTERN_LINE,a6],a5
    cmpa.w [PatternMask],a5
    ble GoDown
    move.l [PatternPlace],[Frame::PATTERN_WORD,a6]
    clr.w [Frame::PATTERN_LINE,a6]
    GoDown:
    movea.l [Frame::PATTERN_WORD,a6],a0
    move.w [a7]+,d3
    movem.l [a7]+,a4-a5
    adda.w [FormBytes],a5
    dbf d6,NextLine
    unlk a6
    rts
.endproc
