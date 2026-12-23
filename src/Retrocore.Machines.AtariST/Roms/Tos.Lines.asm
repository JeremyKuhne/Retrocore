; retrocore: style=strict
;; TOS 1.04: THE VDI'S START AND ITS LINES
;;
;; How a program gets to the VDI and to the line-A routines, and the first of these: lines with and without the blitter,
;; the lines of filled polygons, and horizontal lines. Coordinates are words that count pixels from the screen's left
;; upper corner. Tos.asm describes the system as a whole.

;; The VDI, which GEMDOS's trap #2 comes to. It keeps the addresses of the call's five arrays, copies the points, as the
;; call changes them, and runs the call.
;; In: d1 = the address of five longs: the addresses of the control array, the words given, the points given, the words
;;   answered and the points answered
;; Out: d0 = <AnswersSizes>
.proc VdiTrap
    movem.l d1-d7/a0-a6,-[a7]
    movea.l d1,a0
    lea [CallControl],a1
    lea [CallPoints],a3

    ; The points' address becomes that of the copy, <CallPoints>.
    movea.l [a0]+,a2
    move.l a2,[a1]+
    move.l [a0]+,[a1]+
    movea.l [a0]+,a4
    move.l a3,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+ ; <PointOutput>

    ; No more than <MOST_POINTS> are copied. The program's own number is changed meanwhile, and gets back its value
    ; after the call.
    move.w [2,a2],d0
    move.w d0,-[a7]
    beq Run
    move.w #MOST_POINTS,d1
    cmp.w d1,d0
    ble CopyPoints
    move.w d1,d0
    move.w d1,[2,a2]

    ; A long for each point: first those that are left when the number is divided by eight, and then eight at a time.
    CopyPoints:
    move.w d0,d1
    asr.w #3,d0
    andi.w #7,d1
    add.w d1,d1
    neg.w d1
    jmp [TestEnd,pc,d1.w]
    CopyEight:
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    TestEnd:
    dbf d0,CopyEight
    Run:
    jsr [RunVdi]
    movea.l [CallControl],a0
    move.w [a7]+,[ControlArray::INPUT_POINTS,a0]
    movem.l [a7]+,d1-d7/a0-a6
    move.w [AnswersSizes],d0
    rts
.endproc

;; The line-A routines: the processor comes here for an instruction whose first hexadecimal digit is $A. The last three
;; digits are the routine's number, and one above 15 does nothing.
;; In: a7 = the exception's stack: the status register, and the address of the instruction
;; Out: d0-d2, a0-a2 = as the routine leaves them
.proc LineATrap
    .enum Frame
        RETURN = 2
    .endenum
    movea.l [Frame::RETURN,a7],a1
    move.w [a1],d2
    and.w #$0FFF,d2
    addq.l #2,a1
    move.l a1,[Frame::RETURN,a7]
    cmp.w #15,d2
    bhi Return
    lsl.w #2,d2
    movea.l [LineARoutines,pc,d2.w],a1
    movem.l d3-d7/a3-a5,-[a7]
    jsr [a1]
    movem.l [a7]+,d3-d7/a3-a5
    Return:
    rte
.endproc

;; The line-A routine 0: answers with the addresses of the variables, fonts and routines.
;; Out: d0 = the address of <ScreenPlanes>, from which the documents count the variables; a0 = the same; a1 =
;;   <LineAFonts>; a2 = <LineARoutines>
.proc GetLineA
    lea [ScreenPlanes],a0
    move.l a0,d0
    lea [LineAFonts],a1
    lea [LineARoutines],a2
    rts
.endproc

;; The line-A routines 0 to 15.
LineARoutines:
    Long GetLineA
    Long PutPixel
    Long GetPixel
    Long DrawLine
    Long DrawRow
    Long DrawRectangle
    Long DrawPolygonRow
    Long CopyBits
    Long DrawCharacter
    Long ShowPointerCall
    Long HidePointer
    Long SetPointerForm
    Long UndrawPointer
    Long DrawPointer
    Long CopyRaster
    Long FillContour

;; The headers of the three fonts, and 0 after them.
LineAFonts:
    Long Font6x6
    Long Font8x8
    Long Font8x16
    Long 0

;; <FillAbort> for the VDI's own contour fill: goes on.
;; Out: d0 = 0
.proc NeverAbort
    moveq #0,d0
    rts
.endproc

;; The root of the sum of two squares, rounded down: the length of a line by what it spans across and down. The root
;; lies between a power of 2 and its double, and halving the space between the two finds it.
;; In: a7 = the stack, with the return address and the two numbers, words
;; Out: d0 = the length in its low word
;; Uses: d1-d4
.proc GetDistance
    .enum Frame
        ACROSS = 4
        DOWN = 6
    .endenum
    move.w [Frame::ACROSS,a7],d0
    muls d0,d0
    move.w [Frame::DOWN,a7],d1
    muls d1,d1
    add.l d0,d1
    beq Return
    move.l d1,d0

    ; Half the number of the sum's highest bit is the number of the root's.
    moveq #0,d2
    cmp.l #WORD_LIMIT,d1
    bcs FindHighest
    swap d1
    moveq #16,d2
    FindHighest:
    cmp.w #1,d1
    beq GetPower
    addq.w #1,d2
    lsr.w #1,d1
    bra FindHighest
    GetPower:
    asr.w #1,d2
    moveq #1,d3
    asl.w d2,d3

    ; D3 is too small or right, and D2 is too large.
    move.w d3,d2
    add.w d2,d2
    bne Halve
    subq.w #1,d2
    Halve:
    move.w d2,d1
    sub.w d3,d1
    cmp.w #1,d1
    beq Found
    asr.w #1,d1
    add.w d3,d1
    move.w d1,d4
    mulu d1,d1
    cmp.l d0,d1
    bhi TooLarge
    bcs TooSmall
    move.w d4,d0
    rts
    TooLarge:
    move.w d4,d2
    bra Halve
    TooSmall:
    move.w d4,d3
    bra Halve
    Found:
    move.w d3,d0
    Return:
    rts
.endproc

;; The line-A routine 6: fills one line of a polygon. It finds the columns where the polygon's edges cross the line,
;; sorts them, and fills between the first and the second, the third and the fourth, and so on. An edge counts from its
;; upper end on, but not at its lower end.
;; In: CallControl, PointInput = the number of edges, and the corners, of which the last is the first one again; Y1 =
;;   the line; Clips = whether to draw only from <ClipLeft> to <ClipRight>. How to draw is as for <DrawRow>
;; Uses: d0-d7, a0-a5
.proc DrawPolygonRow
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d0
    subq.w #1,d0
    movea.l [PointInput],a0
    lea [RowCrossings],a1
    clr.w [Crossings]
    NextEdge:
    move.w [6,a0],d1
    move.w [2,a0],d2
    sub.w d2,d1
    beq TestEnd

    ; The edge crosses the line when just one of its ends is below it.
    move.w [Y1],d3
    move.w d3,d4
    sub.w d2,d4
    sub.w [6,a0],d3
    move.w d4,d2
    eor.w d3,d2
    bpl TestEnd

    ; The column by the part of the edge down to the line, rounded: that much of twice the width, and then half of it.
    move.w [4,a0],d2
    sub.w [0,a0],d2
    add.w d2,d2
    muls d2,d4
    divs d1,d4
    bpl RoundUp
    neg.w d4
    addq.w #1,d4
    asr.w #1,d4
    neg.w d4
    bra KeepColumn
    RoundUp:
    addq.w #1,d4
    asr.w #1,d4
    KeepColumn:
    add.w [0,a0],d4
    move.w d4,[a1]+
    addq.w #1,[Crossings]
    TestEnd:
    lea [4,a0],a0
    dbf d0,NextEdge
    move.w [Crossings],d0
    bne Fill
    rts
    Fill:
    lea [RowCrossings],a0
    bsr.w SortWords
    move.w [Crossings],d0
    asr.w #1,d0
    subq.w #1,d0
    tst.w [Clips]
    bne NextCutPiece
    NextPiece:
    move.w [a1]+,[X1]
    move.w [a1]+,[X2]
    move.w d0,-[a7]
    move.l a1,-[a7]
    bsr.w DrawRow
    movea.l [a7]+,a1
    move.w [a7]+,d0
    dbf d0,NextPiece
    rts

    ; The same, with the columns cut to those to draw in.
    NextCutPiece:
    move.w [a1]+,[X1]
    move.w [a1]+,[X2]
    move.w [ClipLeft],d1
    move.w [X1],d2
    move.w [X2],d3
    cmp.w d1,d2
    bge CutRight
    cmp.w d1,d3
    blt TestCutEnd
    move.w d1,[X1]
    CutRight:
    move.w [ClipRight],d1
    cmp.w d1,d3
    ble DrawPiece
    cmp.w d1,d2
    bgt TestCutEnd
    move.w d1,[X2]
    DrawPiece:
    move.w d0,-[a7]
    move.l a1,-[a7]
    bsr.w DrawRow
    movea.l [a7]+,a1
    move.w [a7]+,d0
    TestCutEnd:
    dbf d0,NextCutPiece
    rts
.endproc

;; Sorts numbers, with their sign, from the smallest to the largest.
;; In: d0 = how many; a0 = their address
;; Out: a1 = their address, when there are at least two
;; Uses: d0-d2, a0
.proc SortWords
    subq.w #2,d0
    bcs Return
    move.w d0,d1
    movea.l a0,a1
    NextRound:
    move.w d1,d0
    movea.l a1,a0
    NextPair:
    move.w [a0]+,d2
    cmp.w [a0],d2
    ble TestEnd
    move.w [a0],[-2,a0]
    move.w d2,[a0]
    TestEnd:
    dbf d0,NextPair
    dbf d1,NextRound
    Return:
    rts
.endproc

;; Multiplies two numbers and divides the product by a third, rounded to the nearest whole number. With a negative
;; product the result may come out 1 too near to 0: unless its whole part is 0, its rest is taken 1 too small, so that
;; one of just half the divisor or a bit more isn't rounded.
;; In: a7 = the stack, with the return address and the three numbers, words
;; Out: d0 = the result in its low word
;; Uses: d1-d2
.proc Scale
    .enum Frame
        FACTOR = 4
        OTHER_FACTOR = 6
        DIVISOR = 8
    .endenum
    ; D1 is the result's sign: 1 or -1.
    moveq #1,d1
    move.w [Frame::OTHER_FACTOR,a7],d0
    muls [Frame::FACTOR,a7],d0
    bge Divide
    neg.w d1
    Divide:
    move.w [Frame::DIVISOR,a7],d2
    divs d2,d0
    tst.w d2
    bge Round
    neg.w d1
    neg.w d2

    ; From half of the divisor on, the rest makes the result larger by 1.
    Round:
    move.l d3,-[a7]
    move.l d0,d3
    bge TestRest
    neg.l d3
    TestRest:
    swap d3
    add.w d3,d3
    cmp.w d2,d3
    blt Return
    add.w d1,d0
    Return:
    move.l [a7]+,d3
    rts
.endproc

;; The place of a pixel on the screen.
;; In: d0 = its column; d1 = its line
;; Out: d0 = its number in the word, from the left; d1 = the distance of its word in plane 0 from the screen's start, in
;;   bytes
.proc GetPixelPlace
    move.w d2,-[a7]
    move.w d3,-[a7]
    muls [LineBytes],d1
    move.w [ScreenPlanes],d3
    move.b [ColumnShifts - 1,pc,d3.w],d3
    move.w d0,d2
    ext.l d2
    and.w #~LAST_PIXEL & $FFFF,d2
    asr.w d3,d2
    add.l d2,d1
    and.w #LAST_PIXEL,d0
    move.w [a7]+,d3
    move.w [a7]+,d2
    rts
.endproc

;; For 1 to 4 planes and on: how many bits to the right the column of a word goes to give its distance, 1 byte for 8
;; pixels in each plane.
ColumnShifts:
    .byte $03, $02, 0, $01, 0, 0, 0, 0

;; The line-A routine 3: draws a line with the pattern in <LineMask>, which is then turned so that the next line goes on
;; with it. Vertical lines go to the routine in <DrawLineRoutine>, horizontal ones to <DrawMaskedRow>, and all others to
;; <DrawSlope>.
;; In: X1, Y1, X2, Y2 = the line's ends; LineMask = the pattern; IsLastLine = 0 to leave out the last pixel with
;;   <WriteModes::INVERT>, or by a fault the first one of a sloping line to the left; WriteMode = how to draw, in the
;;   color from <ColorBit0> on
;; Uses: d0-d7, a0-a5
.proc DrawLine
    lea [ScreenPlanes],a4
    moveq #2,d0
    movem.w [X1 - ScreenPlanes,a4],d4-d7
    cmp.w d5,d7
    beq.w DrawMaskedRow
    cmp.w d4,d6
    bne.w DrawSlope
    movea.l [DrawLineRoutine - ScreenPlanes,a4],a5
    jmp [a5]
.endproc

;; Draws a vertical line with the blitter, whose halftone words have a bit of the pattern each: all set or all clear.
;; In: d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a3, a5
.proc BlitVerticalLine
    lea [BlitterControl & BUS_LINES],a5
    not.w d4
    and.w #LAST_PIXEL,d4
    clr.w d0
    bset d4,d0
    move.w d0,[BlitterFirstMask - BlitterControl,a5]

    ; The address of the line's first word.
    move.w [0,a4],d0
    move.w d0,d1
    add.w d1,d1
    subq.w #1,d0
    movea.l [_v_bas_ad],a1
    asr.w #4,d6
    muls d6,d1
    adda.l d1,a1
    move.w [LineBytes - ScreenPlanes,a4],d2
    muls d5,d2
    adda.l d2,a1
    moveq #7,d2
    move.w [FormBytes - ScreenPlanes,a4],d1
    lea [LineMask - ScreenPlanes,a4],a3
    move.w [a3],d3

    ; The halftone words go with the line's direction, as the blitter counts their numbers up or down with
    ; <BlitterTargetSkip>'s sign.
    sub.w d5,d7
    bge GoesDown
    neg.w d7
    neg.w d1
    lea [BlitterSourceStep - BlitterControl,a5],a0
    NextUpBit:
    add.w d3,d3
    subx.w d4,d4
    move.w d4,-[a0]
    add.w d3,d3
    subx.w d4,d4
    move.w d4,-[a0]
    dbf d2,NextUpBit
    move.w #BLITTER_GO | $0F00,d2
    bra GetRules
    GoesDown:
    lea [BlitterHalftone - BlitterControl,a5],a0
    NextDownBit:
    add.w d3,d3
    subx.w d4,d4
    move.w d4,[a0]+
    add.w d3,d3
    subx.w d4,d4
    move.w d4,[a0]+
    dbf d2,NextDownBit
    move.w #BLITTER_GO,d2
    GetRules:
    move.w d1,[BlitterTargetSkip - BlitterControl,a5]
    addq.w #1,d7

    ; The two words of rules for <WriteMode>.
    lea [HalftoneRules],a2
    move.w [WriteMode - ScreenPlanes,a4],d1
    lsl.w #2,d1
    adda.w d1,a2
    subq.w #8,d1
    bne TurnMask
    tst.w [IsLastLine - ScreenPlanes,a4]
    bne TurnMask
    subq.w #1,d7

    ; The pattern goes on where this line ends.
    TurnMask:
    move.w d7,d1
    move.w [a3],d3
    and.w #LAST_PIXEL,d1
    rol.w d1,d3
    move.w d3,[a3]
    lea [ColorBit0 - ScreenPlanes,a4],a3
    moveq #2,d4
    move.w #1,[BlitterColumns - BlitterControl,a5]

    ; The blitter draws the line in one plane after the other.
    NextPlane:
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d7,[BlitterLines - BlitterControl,a5]
    tst.w [a3]+
    sne d3
    and.w d4,d3
    move.w [0,a2,d3.w],[BlitterInput - BlitterControl,a5]
    move.w d2,[a5]
    Wait:
    tas [a5]
    nop
    bmi Wait
    addq.w #2,a1
    dbf d0,NextPlane
    rts
.endproc

;; Draws a horizontal line with <LineMask>, which starts with its first pixel at a word's start, and not at the line's.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
.proc DrawMaskedRow
    cmp.w [WriteMode - ScreenPlanes,a4],d0
    bne Order
    tst.w [IsLastLine - ScreenPlanes,a4]
    bne Order
    cmp.w d4,d6
    beq Order
    blt LeaveOutLast
    subq.w #2,d6
    LeaveOutLast:
    addq.w #1,d6
    move.w d6,[X2 - ScreenPlanes,a4]
    Order:
    cmp.w d4,d6
    bge Draw
    exg d4,d6

    ; The pattern is turned all the same, as if it started at the line's first pixel.
    Draw:
    move.w d6,d1
    sub.w d4,d1
    addq.w #1,d1
    and.w #LAST_PIXEL,d1
    lea [LineMask - ScreenPlanes,a4],a0
    clr.w d0
    move.w d1,-[a7]
    bsr.w DrawWordRow
    move.w [a7]+,d1
    move.w [a0],d0
    rol.w d1,d0
    move.w d0,[a0]
    rts
.endproc

;; Draws a line that is not horizontal, pixel by pixel, on a screen of up to eight planes. One of eight loops does it,
;; by <WriteMode> and by whether the line goes further across or down. They call a small routine on the stack that sets
;; a pixel to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
.proc DrawSlope
    ; Room for the routine: a word for each plane and one for the jump back.
    lea [-$14,a7],a7
    move.w [0,a4],d3
    cmp.w #8,d3
    bhi.w Return
    cmp.w [WriteMode - ScreenPlanes,a4],d0
    beq GoRight
    movea.l a7,a2
    bsr.w MakePixelRoutine

    ; The line is drawn from left to right.
    GoRight:
    cmp.w d4,d6
    bge GetPlace
    exg d4,d6
    exg d5,d7

    ; A0 is the address of its first word, D1 the pixel in it, D3 the bytes to the next word of the plane, and A1 those
    ; to the next line.
    GetPlace:
    sub.w d4,d6
    moveq #0,d1
    movea.l d1,a5
    move.w d4,d0
    not.w d0
    and.w #LAST_PIXEL,d0
    bset d0,d1
    movea.l [_v_bas_ad],a0
    move.w [0,a4],d3
    add.w d3,d3
    move.w [LineBytes - ScreenPlanes,a4],d2
    muls d5,d2
    adda.l d2,a0
    asr.w #4,d4
    muls d3,d4
    adda.l d4,a0
    move.w [FormBytes - ScreenPlanes,a4],d0

    ; With more columns than lines, or as many, the second four loops are used.
    sub.w d5,d7
    bge GetSteps
    neg.w d7
    neg.w d0
    GetSteps:
    movea.w d0,a1
    cmp.w d6,d7
    bgt GetStart
    exg d6,d7
    lea [$10,a5],a5

    ; D4 says when to take a step to the side: it changes by D5, twice the smaller distance, after a pixel without one,
    ; and by D6 after a pixel with one, which it asks for when it isn't negative.
    GetStart:
    move.w d6,d4
    add.w d4,d4
    move.w d4,d5
    sub.w d7,d4
    move.w d4,d6
    sub.w d7,d6

    ; With <WriteModes::INVERT>, the pixel at the right end may be left out. When the line was given from right to left,
    ; that is its first one and not its last, which is a fault, and the pattern starts at the line's end as well.
    move.w [WriteMode - ScreenPlanes,a4],d0
    lsl.w #2,d0
    adda.w d0,a5
    subq.w #8,d0
    bne TurnMask
    tst.w [IsLastLine - ScreenPlanes,a4]
    bne TurnMask
    subq.w #1,d7
    TurnMask:
    lea [LineMask - ScreenPlanes,a4],a3
    move.w [a3],d0
    move.w d7,d2
    addq.w #1,d2
    and.w #LAST_PIXEL,d2
    rol.w d2,d0
    move.w [a3],d2
    move.w d0,[a3]
    move.w d1,d0
    not.w d0

    ; A5 is the loop, A3 the end of its instructions that clear a pixel, and A4 the first of them for this many planes.
    lea [SlopeLoops,pc,a5.w],a5
    movea.l a5,a3
    adda.w [a5]+,a3
    movea.l a3,a4
    suba.w d3,a4
    adda.w [a5],a5
    jsr [a5]
    Return:
    lea [$14,a7],a7
    rts
.endproc

;; For each <WriteModes> with lines that go further down, and then for each with the others: the end of the loop's
;; instructions for each plane, and the loop, each as the distance from its own place.
SlopeLoops:
    .dbyt SteepReplace::Step - SlopeLoops
    .dbyt SteepReplace - SlopeLoops - 2
    .dbyt SteepTransparent::Step - SlopeLoops - 4
    .dbyt SteepTransparent - SlopeLoops - 6
    .dbyt SteepInvert::Step - SlopeLoops - 8
    .dbyt SteepInvert - SlopeLoops - 10
    .dbyt SteepTransparent::Step - SlopeLoops - 12
    .dbyt SteepReverse - SlopeLoops - 14
    .dbyt FlatReplace::Step - SlopeLoops - 16
    .dbyt FlatReplace - SlopeLoops - 18
    .dbyt FlatTransparent::Step - SlopeLoops - 20
    .dbyt FlatTransparent - SlopeLoops - 22
    .dbyt FlatInvert::Step - SlopeLoops - 24
    .dbyt FlatInvert - SlopeLoops - 26
    .dbyt FlatTransparent::Step - SlopeLoops - 28
    .dbyt FlatReverse - SlopeLoops - 30

;; Writes a routine that sets a pixel to the color: <PixelInstructions> for each plane, and the jump.
;; In: d3 = the number of planes; a2 = the room for it; a4 = <ScreenPlanes>
;; Uses: d0-d3, a0-a1
.proc MakePixelRoutine
    subq.w #1,d3
    movem.w [PixelInstructions,pc],d0-d2
    movea.l a2,a0
    lea [ColorBit0 - ScreenPlanes,a4],a1
    NextPlane:
    tst.w [a1]+
    bne SetBit
    move.w d0,[a0]+
    dbf d3,NextPlane
    move.w d2,[a0]+
    rts
    SetBit:
    move.w d1,[a0]+
    dbf d3,NextPlane
    move.w d2,[a0]+
    rts
.endproc

;; The parts of the routine that <MakePixelRoutine> writes: what clears a pixel in a plane, what sets it, and what ends
;; the routine.
.proc PixelInstructions
    and.w d0,[a5]+
    or.w d1,[a5]+
    jmp [a3]
.endproc

;; Draws a line that goes further down, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d3 = the bytes to the plane's next
;;   word; d4 = what decides on a step to the side; d5 = what is added to it after a pixel without one; d6 = what is
;;   added after a pixel with one; d7 = the number of pixels less 1; a0 = the pixel's word in plane 0; a1 = the bytes to
;;   the next line; a2 = <MakePixelRoutine>'s routine; a3 = `SteepReplace::Step`; a4 = the last instructions before it,
;;   one for each plane
;; Uses: d0-d2, d4, d7, a0, a5
.proc SteepReplace
    rol.w #1,d2
    bcc Clear
    movea.l a0,a5
    jmp [a2]
    Clear:
    movea.l a0,a5
    jmp [a4]
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    Step:
    adda.w a1,a0
    tst.w d4
    bmi Count2
    ror.w #1,d0
    ror.w #1,d1
    bcc Count
    adda.w d3,a0
    Count:
    add.w d6,d4
    dbf d7,SteepReplace
    rts
    Count2:
    add.w d5,d4
    dbf d7,SteepReplace
    rts
.endproc

;; As <SteepTransparent>, with the pattern's clear bits in the color.
.proc SteepReverse
    not.w d2
    ; It goes on in <SteepTransparent>.
.endproc

;; Draws a line that goes further down, with the pattern's set bits in the color, where the others change nothing. It is
;; given what <SteepReplace> is, but for A4.
.proc SteepTransparent
    rol.w #1,d2
    bcc Step
    movea.l a0,a5
    jmp [a2]
    Step:
    adda.w a1,a0
    tst.w d4
    bmi Count2
    ror.w #1,d0
    ror.w #1,d1
    bcc Count
    adda.w d3,a0
    Count:
    add.w d6,d4
    dbf d7,SteepTransparent
    rts
    Count2:
    add.w d5,d4
    dbf d7,SteepTransparent
    rts
.endproc

;; Draws a line that goes further down, where the pattern's set bits invert all planes. It is given what <SteepReplace>
;; is, but for D0 and A2.
.proc SteepInvert
    rol.w #1,d2
    bcc Step
    movea.l a0,a5
    jmp [a4]
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    Step:
    adda.w a1,a0
    tst.w d4
    bmi Count2
    ror.w #1,d1
    bcc Count
    adda.w d3,a0
    Count:
    add.w d6,d4
    dbf d7,SteepInvert
    rts
    Count2:
    add.w d5,d4
    dbf d7,SteepInvert
    rts
.endproc

;; Draws a line that goes further across or as far, with the pattern's set bits in the color and the others in the
;; background's. It is given what <SteepReplace> is.
.proc FlatReplace
    rol.w #1,d2
    bcc Clear
    movea.l a0,a5
    jmp [a2]
    Clear:
    movea.l a0,a5
    jmp [a4]
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    and.w d0,[a5]+
    Step:
    ror.w #1,d0
    ror.w #1,d1
    bcc TestIt
    adda.w d3,a0
    TestIt:
    tst.w d4
    bmi Count
    add.w d6,d4
    adda.w a1,a0
    dbf d7,FlatReplace
    rts
    Count:
    add.w d5,d4
    dbf d7,FlatReplace
    rts
.endproc

;; As <FlatTransparent>, with the pattern's clear bits in the color.
.proc FlatReverse
    not.w d2
    ; It goes on in <FlatTransparent>.
.endproc

;; Draws a line that goes further across or as far, with the pattern's set bits in the color, where the others change
;; nothing. It is given what <SteepReplace> is, but for A4.
.proc FlatTransparent
    rol.w #1,d2
    bcc Step
    movea.l a0,a5
    jmp [a2]
    Step:
    ror.w #1,d0
    ror.w #1,d1
    bcc TestIt
    adda.w d3,a0
    TestIt:
    tst.w d4
    bmi Count
    add.w d6,d4
    adda.w a1,a0
    dbf d7,FlatTransparent
    rts
    Count:
    add.w d5,d4
    dbf d7,FlatTransparent
    rts
.endproc

;; Draws a line that goes further across or as far, where the pattern's set bits invert all planes. It is given what
;; <SteepReplace> is, but for D0 and A2.
.proc FlatInvert
    rol.w #1,d2
    bcc Step
    movea.l a0,a5
    jmp [a4]
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    eor.w d1,[a5]+
    Step:
    ror.w #1,d1
    bcc TestIt
    adda.w d3,a0
    TestIt:
    tst.w d4
    bmi Count
    add.w d6,d4
    adda.w a1,a0
    dbf d7,FlatInvert
    rts
    Count:
    add.w d5,d4
    dbf d7,FlatInvert
    rts
.endproc

;; <BlitterInput> and <BlitterRule> for each <WriteModes>: for a plane whose bit of the color is clear, and for one
;; where it is set.
HalftoneRules:
    .dbyt BLITTER_HALFTONE << 8 | LogicRules::CLEAR, BLITTER_HALFTONE << 8 | LogicRules::COPY
    .dbyt BLITTER_HALFTONE << 8 | LogicRules::ERASE, BLITTER_HALFTONE << 8 | LogicRules::OR
    .dbyt BLITTER_HALFTONE << 8 | LogicRules::XOR, BLITTER_HALFTONE << 8 | LogicRules::XOR
    .dbyt BLITTER_HALFTONE << 8 | LogicRules::AND, BLITTER_HALFTONE << 8 | LogicRules::OR_INVERTED

;; For each pixel of a word, the bits from it to the word's right end, and at last none. The word after a pixel's has
;; the bits to its right.
PixelsFrom:
    .dbyt $FFFF, $7FFF, $3FFF, $1FFF, $0FFF, $07FF, $03FF, $01FF
    .dbyt $00FF, $007F, $003F, $001F, $000F, $0007, $0003, $0001
    .dbyt 0

;; The line-A routine 4: draws a horizontal line with the pattern at <PatternPlace>.
;; In: X1, Y1, X2 = the line, from left to right; PatternMask = the bits of the line's number that choose the pattern's
;;   word; PatternPlanes = whether each plane has words of its own; WriteMode = how to draw, in the color from
;;   <ColorBit0> on
;; Uses: d0-d7, a0-a5
.proc DrawRow
    lea [ScreenPlanes],a4
    movem.w [X1 - ScreenPlanes,a4],d4-d6
    ; It goes on in <DrawPatternRow>.
.endproc

;; <DrawRow> with the line in registers.
;; In: d4 = the first column; d5 = the line; d6 = the last column; a4 = <ScreenPlanes>
.proc DrawPatternRow
    move.w d5,d0
    and.w [PatternMask - ScreenPlanes,a4],d0
    add.w d0,d0
    movea.l [PatternPlace - ScreenPlanes,a4],a0
    adda.w d0,a0

    ; A pattern with words for each plane has 16 of them, one plane after the other.
    tst.w [PatternPlanes - ScreenPlanes,a4]
    sne d0
    and.w #32,d0
    ; It goes on in <DrawWordRow>.
.endproc

;; <DrawRow> with a pattern word's address.
;; In: d0 = the bytes from there to the next plane's word, or 0; d4 = the first column; d5 = the line; d6 = the last
;;   column; a0 = the pattern word's address; a4 = <ScreenPlanes>
.proc DrawWordRow
    ; D1 is the first word's number, D2 the number of words less 1, D4 the bits to draw in the first and D6 those in the
    ; last. With one word, D4 has them all.
    move.w d4,d1
    asr.w #4,d1
    move.w d6,d2
    asr.w #4,d2
    moveq #15,d3
    and.w d3,d4
    add.w d4,d4
    move.w [PixelsFrom,pc,d4.w],d4
    and.w d3,d6
    add.w d6,d6
    move.w [PixelsFrom + 2,pc,d6.w],d6
    not.w d6
    sub.w d1,d2
    bne Draw
    and.w d6,d4
    Draw:
    movea.l [DrawRowRoutine - ScreenPlanes,a4],a5
    jmp [a5]
.endproc

;; <DrawRow> with the blitter, which has the pattern's word as its first halftone word.
;; In: d0 = the bytes to the next plane's pattern word, or 0; d1 = the first word's number; d2 = the number of words
;;   less 1; d4 = the bits to draw in the first; d5 = the line; d6 = the bits to draw in the last; a0 = the pattern
;;   word's address; a4 = <ScreenPlanes>
;; Uses: d1-d7, a0-a5
.proc BlitRow
    lea [BlitterControl & BUS_LINES],a5

    ; <BlitterColumns>, the three masks and <BlitterTargetStep>.
    clr.w [BlitterSourceStep - BlitterControl,a5]
    addq.w #1,d2
    move.w d2,[BlitterColumns - BlitterControl,a5]
    lea [BlitterFirstMask - BlitterControl,a5],a3
    move.w d4,[a3]+
    move.w #$FFFF,[a3]+
    move.w d6,[a3]+
    move.w [a4],d2
    move.w d2,d7
    subq.w #1,d7
    add.w d2,d2
    move.w d2,[a3]+

    ; The address of the first word.
    movea.l [_v_bas_ad],a1
    muls [LineBytes - ScreenPlanes,a4],d5
    adda.l d5,a1
    muls d2,d1
    adda.l d1,a1
    lea [BlitterHalftone - BlitterControl,a5],a2
    lea [ColorBit0 - ScreenPlanes,a4],a3
    move.w [WriteMode - ScreenPlanes,a4],d2
    add.w d2,d2
    add.w d2,d2
    lea [HalftoneRules,pc],a4
    adda.w d2,a4
    moveq #2,d3
    move.w #BLITTER_GO,d4
    moveq #1,d6
    NextPlane:
    move.w [a0],[a2]
    adda.w d0,a0
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d6,[BlitterLines - BlitterControl,a5]
    tst.w [a3]+
    sne d2
    and.w d3,d2
    move.w [0,a4,d2.w],[BlitterInput - BlitterControl,a5]
    move.w d4,[a5]
    Wait:
    tas [a5]
    nop
    bmi Wait
    addq.l #2,a1
    dbf d7,NextPlane
    rts
.endproc
