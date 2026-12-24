; retrocore: style=strict
;; TOS 1.00: THE VDI'S LINES
;;
;; What TOS 1.00 draws lines with, one plane after the other: lines with the pattern in <LineMask>, and horizontal lines
;; with a pattern. Coordinates are words that count pixels from the screen's left upper corner. Tos.Lines.asm has the
;; routines of the later versions, and what TOS 1.00 has in common with them.

;; The place of a pixel on the screen.
;; In: d0 = its column; d1 = its line
;; Out: d0 = its number in the word, from the left; d1 = the distance of its word in plane 0 from the screen's start, in
;;   bytes
.proc GetPixelPlace
    move.w d2,-[a7]
    move.w d3,-[a7]
    mulu [LineBytes],d1
    move.w [ScreenPlanes],d3
    move.b [ColumnShifts - 1,pc,d3.w],d3
    move.w d0,d2
    and.w #$F,d0
    and.w #$FFF0,d2
    lsr.w d3,d2
    add.w d2,d1
    move.w [a7]+,d3
    move.w [a7]+,d2
    rts
.endproc

;; For 1 to 4 planes and on: how many bits to the right the column of a word goes to give its distance, 1 byte for 8
;; pixels in each plane. Three planes are not meant to be.
ColumnShifts:
    .byte 3, 2, 0, 1

;; The line-A routine 3: draws a line with the pattern in <LineMask>, which is then turned so that the next line goes on
;; with it. Horizontal lines go to <DrawMaskedRow>, and all others to <DrawSlope>.
;; In: X1, Y1, X2, Y2 = the line's ends; LineMask = the pattern; IsLastLine = 0 to leave out the last pixel with
;;   <WriteModes::INVERT>, or by a fault the first one of a sloping line to the left; WriteMode = how to draw, in the
;;   color from <ColorBit0> on
;; Uses: d0-d7, a0-a5
.proc DrawLine
    movea.l [_v_bas_ad],a5
    lea [ColorBit0],a4
    move.w [ScreenPlanes],d6
    move.w d6,d3
    asl.w #1,d6
    subq.w #1,d3
    move.w [FormBytes],d7
    move.w [X2],d5
    sub.w [X1],d5
    bmi Leftwards
    move.w [X1],d0
    move.w [Y1],d1
    bsr GetPixelPlace
    adda.w d1,a5
    move.w [Y2],d4
    sub.w [Y1],d4
    bne.w DrawSlope
    cmpi.w #2,[WriteMode]
    bne DrawRightwards
    tst.w [IsLastLine]
    bne DrawRightwards
    tst.w d5
    beq DrawRightwards
    subq.w #1,[X2]
    DrawRightwards:
    bsr.w DrawMaskedRow
    move.w [X2],d0
    sub.w [X1],d0
    bra TurnMask
    Leftwards:
    move.w [X2],d0
    move.w [Y2],d1
    bsr.w GetPixelPlace
    adda.w d1,a5
    neg.w d5
    move.w [Y1],d4
    sub.w [Y2],d4
    bne DrawSlope
    cmpi.w #WriteModes::INVERT,[WriteMode]
    bne DrawLeftwards
    tst.w [IsLastLine]
    bne DrawLeftwards
    tst.w d5
    beq DrawLeftwards
    addq.w #1,[X2]
    addq.w #1,d0
    and.w #$F,d0
    bne DrawLeftwards
    adda.w d6,a5
    DrawLeftwards:
    bsr.w DrawMaskedRowBack
    move.w [X1],d0
    sub.w [X2],d0

    ; The pattern goes on where this line has ended.
    TurnMask:
    addq.w #1,d0
    and.w #$F,d0
    move.w [LineMask],d1
    rol.w d0,d1
    move.w d1,[LineMask]
    rts
.endproc

;; Draws a line that is not horizontal, pixel by pixel. One of eight loops does it for each plane, by <WriteMode> and by
;; whether the line goes further across or down.
;; In: d0 = the left end's number in its word; d3 = the planes less 1; d4 = how far the line goes down, and the flags
;;   for it; d5 = how far it goes across; d6 = the bytes from a word to the plane's next one; d7 = those from a line to
;;   the next; a4 = <ColorBit0>; a5 = the left end's word in plane 0
;; Uses: d0-d5, d7, a1-a5
.proc DrawSlope
    bpl ChooseLoop
    neg.w d4
    neg.w d7
    ChooseLoop:
    asl.w #1,d0
    move.w [PixelBits,pc,d0.w],d0
    cmp.w d4,d5
    bmi.w DrawSteepSlope
    move.w d5,d2

    ; The line goes further across, or as far. A3 is added to what decides on a step down after a pixel without one, and
    ; A2, 0 or below, after a pixel with one.
    asl.w #1,d4
    movea.w d4,a3
    sub.w d5,d4
    movea.w d4,a2
    suba.w d5,a2
    move.w [LineMask],d1
    move.w [WriteMode],d5
    asl.w #2,d5
    movea.l [FlatLoops,pc,d5.w],a1
    move.w d0,d5
    not.w d5
    jmp [a1]
.endproc

;; For each pixel of a word, its bit.
PixelBits:
    .dbyt $8000, $4000, $2000, $1000, $0800, $0400, $0200, $0100
    .dbyt $0080, $0040, $0020, $0010, $0008, $0004, $0002, $0001

;; For each of <WriteModes>, the loop for a line that goes further across.
FlatLoops:
    Long FlatReplace
    Long FlatTransparent
    Long FlatInvert
    Long FlatReverse

;; Draws a line that goes further across, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the pixel's bit; d1 = the pattern; d2 = the pixels less 1; d3 = the planes less 1; d4 = what decides on a
;;   step down; d5 = all bits but the pixel's; d6 = the bytes to the plane's next word; d7 = the bytes to the next line;
;;   a2, a3 = what is added to D4 after a step and without one; a4 = the plane's bit of the color, a word; a5 = the
;;   pixel's word
;; Uses: d0-d5, a4-a5
.proc FlatReplace
    movem.w d0-d2/d4-d5,-[a7]

    ; Without the plane's bit in the color, all of the line's pixels become 0.
    move.l a5,-[a7]
    tst.w [a4]+
    bne NextPixel
    clr.w d1
    NextPixel:
    rol.w #1,d1
    bcc Clear
    or.w d0,[a5]
    bra StepAcross
    Clear:
    and.w d5,[a5]
    StepAcross:
    ror.w #1,d5
    ror.w #1,d0
    bcc TestStep
    adda.w d6,a5
    TestStep:
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    adda.w d7,a5
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4-d5
    addq.w #2,a5
    dbf d3,FlatReplace
    bra.w FlatInvert::KeepMask
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane
.endproc

;; Draws a line that goes further across, with the pattern's set bits in the color, where the others change nothing. It
;; is given what <FlatReplace> is.
;; Uses: d0-d5, a4-a5
.proc FlatTransparent
    movem.w d0-d2/d4-d5,-[a7]
    move.l a5,-[a7]
    tst.w [a4]+
    beq NextToClear
    NextPixel:
    rol.w #1,d1
    bcc StepAcross
    or.w d0,[a5]
    StepAcross:
    ror.w #1,d0
    bcc TestStep
    adda.w d6,a5
    TestStep:
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    adda.w d7,a5
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4-d5
    addq.w #2,a5
    dbf d3,FlatTransparent
    bra FlatInvert::KeepMask
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane

    ; The plane's bit of the color is 0.
    NextToClear:
    rol.w #1,d1
    bcc StepOverCleared
    and.w d5,[a5]
    StepOverCleared:
    ror.w #1,d5
    bcs TestStepOver
    adda.w d6,a5
    TestStepOver:
    tst.w d4
    bmi ClearedWithoutStep
    add.w a2,d4
    adda.w d7,a5
    dbf d2,NextToClear
    bra NextPlane
    ClearedWithoutStep:
    add.w a3,d4
    dbf d2,NextToClear
    bra NextPlane
.endproc

;; Draws a line that goes further across, where the pattern's set bits invert all planes. It is given what <FlatReplace>
;; is.
;; Uses: d0-d4, a5
.proc FlatInvert
    ; The last pixel is left out unless <IsLastLine> says that this is the last line, but one pixel is always drawn.
    tst.w [IsLastLine]
    bne DrawPlane
    subq.w #1,d2
    bne DrawPlane
    addq.w #1,d2
    DrawPlane:
    movem.w d0-d2/d4,-[a7]
    move.l a5,-[a7]
    NextPixel:
    rol.w #1,d1
    bcc StepAcross
    eor.w d0,[a5]
    StepAcross:
    ror.w #1,d0
    bcc TestStep
    adda.w d6,a5
    TestStep:
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    adda.w d7,a5
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4
    addq.w #2,a5
    dbf d3,DrawPlane

    ; The pattern is turned to go on after the line.
    KeepMask:
    addq.w #1,d2
    and.w #$F,d2
    rol.w d2,d1
    move.w d1,[LineMask]
    rts
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane
.endproc

;; As <FlatTransparent>, with the pattern's clear bits in the color.
.proc FlatReverse
    not.w d1
    bsr.w FlatTransparent
    not.w [LineMask]
    rts
.endproc

;; Goes on for <DrawSlope> with a line that goes further down.
;; In: d0 = the left end's bit; d4 = how far it goes down; d5 = how far it goes across; the rest as for <DrawSlope>
.proc DrawSteepSlope
    exg d4,d5
    move.w d5,d2
    asl.w #1,d4
    movea.w d4,a3
    sub.w d5,d4
    movea.w d4,a2
    suba.w d5,a2
    move.w [LineMask],d1
    move.w [WriteMode],d5
    asl.w #2,d5
    movea.l [SteepLoops,pc,d5.w],a1
    move.w d0,d5
    not.w d5
    jmp [a1]
.endproc

;; For each of <WriteModes>, the loop for a line that goes further down.
SteepLoops:
    Long SteepReplace
    Long SteepTransparent
    Long SteepInvert
    Long SteepReverse

;; Draws a line that goes further down, with the pattern's set bits in the color and the others in the background's. It
;; is given what <FlatReplace> is, but D4 decides on a step across.
;; Uses: d0-d5, a4-a5
.proc SteepReplace
    movem.w d0-d2/d4-d5,-[a7]
    move.l a5,-[a7]
    tst.w [a4]+
    bne NextPixel
    clr.w d1
    NextPixel:
    rol.w #1,d1
    bcc Clear
    or.w d0,[a5]
    bra StepDown
    Clear:
    and.w d5,[a5]
    StepDown:
    adda.w d7,a5
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    ror.w #1,d5
    ror.w #1,d0
    bcc Count
    adda.w d6,a5
    Count:
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4-d5
    addq.w #2,a5
    dbf d3,SteepReplace
    bra.w FlatInvert::KeepMask
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane
.endproc

;; Draws a line that goes further down, with the pattern's set bits in the color, where the others change nothing. It is
;; given what <SteepReplace> is.
;; Uses: d0-d5, a4-a5
.proc SteepTransparent
    movem.w d0-d2/d4-d5,-[a7]
    move.l a5,-[a7]
    tst.w [a4]+
    beq NextToClear
    NextPixel:
    rol.w #1,d1
    bcc StepDown
    or.w d0,[a5]
    StepDown:
    adda.w d7,a5
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    ror.w #1,d0
    bcc Count
    adda.w d6,a5
    Count:
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4-d5
    addq.w #2,a5
    dbf d3,SteepTransparent
    bra.w FlatInvert::KeepMask
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane

    ; The plane's bit of the color is 0.
    NextToClear:
    rol.w #1,d1
    bcc StepOverCleared
    and.w d5,[a5]
    StepOverCleared:
    adda.w d7,a5
    tst.w d4
    bmi ClearedWithoutStep
    add.w a2,d4
    ror.w #1,d5
    bcs CountCleared
    adda.w d6,a5
    CountCleared:
    dbf d2,NextToClear
    bra NextPlane
    ClearedWithoutStep:
    add.w a3,d4
    dbf d2,NextToClear
    bra NextPlane
.endproc

;; Draws a line that goes further down, where the pattern's set bits invert all planes. It is given what <SteepReplace>
;; is.
;; Uses: d0-d4, a5
.proc SteepInvert
    ; The last pixel is left out, as in <FlatInvert>.
    tst.w [IsLastLine]
    bne DrawPlane
    subq.w #1,d2
    bne DrawPlane
    addq.w #1,d2
    DrawPlane:
    movem.w d0-d2/d4,-[a7]
    move.l a5,-[a7]
    NextPixel:
    rol.w #1,d1
    bcc StepDown
    eor.w d0,[a5]
    StepDown:
    adda.w d7,a5
    tst.w d4
    bmi WithoutStep
    add.w a2,d4
    ror.w #1,d0
    bcc Count
    adda.w d6,a5
    Count:
    dbf d2,NextPixel
    NextPlane:
    movea.l [a7]+,a5
    movem.w [a7]+,d0-d2/d4
    addq.w #2,a5
    dbf d3,DrawPlane
    bra.w FlatInvert::KeepMask
    WithoutStep:
    add.w a3,d4
    dbf d2,NextPixel
    bra NextPlane
.endproc

;; As <SteepTransparent>, with the pattern's clear bits in the color.
.proc SteepReverse
    not.w d1
    bsr.w SteepTransparent
    not.w [LineMask]
    rts
.endproc

;; Draws a horizontal line from <X1> to <X2> with <LineMask>, which starts with its first pixel at a word's start, and
;; not at the line's.
;; In: d0 = the left end's number in its word; d3 = the planes less 1; d6 = the bytes from a word to the plane's next
;;   one; a4 = <ColorBit0>; a5 = the left end's word in plane 0
;; Uses: d0-d5, d7, a0-a5
.proc DrawMaskedRow
    lea [LineMask],a0
    suba.w a1,a1
    movea.w d6,a3
    move.w [X1],d4
    move.w [X2],d2
    bra DrawPatternRow
.endproc

;; <DrawMaskedRow> from <X2> to <X1>, for a line that goes to the left.
;; Uses: d0-d5, d7, a0-a5
.proc DrawMaskedRowBack
    lea [LineMask],a0
    suba.w a1,a1
    movea.w d6,a3
    move.w [X2],d4
    move.w [X1],d2
    bra DrawPatternRow
.endproc

;; The line-A routine 4: draws a horizontal line with the pattern at <PatternPlace>.
;; In: X1, Y1, X2 = the line, from left to right; PatternMask = the bits of the line's number that choose the pattern's
;;   word; PatternPlanes = whether each plane has words of its own; WriteMode = how to draw, in the color from
;;   <ColorBit0> on
;; Uses: d0-d5, d7, a0-a5
.proc DrawRow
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
    and.w [PatternMask],d5
    asl.w #1,d5
    movea.l [PatternPlace],a0

    ; A pattern with words of its own for each plane has 16 of them in a plane.
    adda.w d5,a0
    suba.w a1,a1
    tst.w [PatternPlanes]
    beq DrawPatternRow
    movea.w #32,a1
.endproc

;; <DrawRow> with a pattern word's address.
;; In: d0 = the first pixel's number in its word; d2 = the last column; d3 = the planes less 1; d4 = the first column;
;;   a0 = the pattern word's address; a1 = the bytes from there to the next plane's word, or 0; a3 = the bytes from a
;;   word on the screen to the plane's next one; a4 = <ColorBit0>; a5 = the first pixel's word in plane 0
;; Uses: d0-d5, d7, a0, a2, a4-a5
.proc DrawPatternRow
    ; D0 and D7: the bits to keep in the first word and in the last.
    asl.w #1,d0
    move.w [PixelsFrom,pc,d0.w],d0
    not.w d0
    move.w d2,d7
    and.w #$F,d7
    asl.w #1,d7
    move.w [PixelsFrom + 2,pc,d7.w],d7

    ; D2: the words between the two.
    move.w #4,d5
    asr.w d5,d4
    asr.w d5,d2
    sub.w d4,d2
    subq.w #1,d2
    bpl ChooseRoutine

    ; The line has a single word, and all is kept in the last one.
    addq.w #1,d2
    or.w d7,d0
    moveq #-1,d7
    ChooseRoutine:
    move.w [WriteMode],d5
    asl.w #2,d5
    movea.l [RowRoutines,pc,d5.w],a2
    jmp [a2]
.endproc

;; For each pixel of a word, the bits from it to the word's right end, and at last none. The word after a pixel's, at
;; `PixelsFrom + 2`, has the bits to its right.
PixelsFrom:
    .dbyt $FFFF, $7FFF, $3FFF, $1FFF, $0FFF, $07FF, $03FF, $01FF
    .dbyt $00FF, $007F, $003F, $001F, $000F, $0007, $0003, $0001
    .dbyt $0000

;; For each of <WriteModes>, the routine that draws a horizontal line.
RowRoutines:
    Long ReplaceRow
    Long TransparentRow
    Long InvertRow
    Long ReverseRow

;; Draws a horizontal line, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the bits to keep in the first word; d2 = the words between it and the last, 0 also when there is no other,
;;   and then D7 keeps all of the word behind it; d3 = the planes less 1; d7 = the bits to keep in the last word; a0 =
;;   the pattern's word; a1 = the bytes to the next plane's one; a3 = the bytes to the plane's next word; a4 = the
;;   plane's bit of the color, a word; a5 = the first word
;; Uses: d1, d3-d5, a0, a4-a5
.proc ReplaceRow
    movem.l d2/a5,-[a7]
    move.w [a0],d1
    adda.w a1,a0
    tst.w [a4]+
    bne DrawPlane
    clr.w d1
    DrawPlane:
    move.w [a5],d5
    eor.w d1,d5
    and.w d0,d5
    eor.w d1,d5
    move.w d5,[a5]
    adda.w a3,a5
    bra Count
    NextWord:
    move.w d1,[a5]
    adda.w a3,a5
    Count:
    dbf d2,NextWord
    move.w [a5],d5
    eor.w d1,d5
    and.w d7,d5
    eor.w d1,d5
    move.w d5,[a5]
    movem.l [a7]+,d2/a5
    addq.w #2,a5
    dbf d3,ReplaceRow
    rts
.endproc

;; Draws a horizontal line, with the pattern's set bits in the color, where the others change nothing. It is given what
;; <ReplaceRow> is.
;; Uses: d1, d3-d5, a0, a4-a5
.proc TransparentRow
    move.w [a0],d1
    bsr DrawPlaneOfRow
    dbf d3,TransparentRow
    rts
.endproc

;; Draws a horizontal line, with the pattern's clear bits in the color, where the others change nothing. It is given
;; what <ReplaceRow> is.
;; Uses: d1, d3-d5, a0, a4-a5
.proc ReverseRow
    move.w [a0],d1
    not.w d1
    bsr DrawPlaneOfRow
    dbf d3,ReverseRow
    rts
.endproc

;; Draws the pattern's set bits in one plane.
;; In: d1 = the pattern's word; the rest as for <ReplaceRow>
;; Out: a0 = the next plane's word of the pattern; a4 = its bit of the color; a5 = its first word
;; Uses: d1, d4-d5
.proc DrawPlaneOfRow
    movem.l d2/a5,-[a7]
    adda.w a1,a0
    tst.w [a4]+
    bne SetBits

    ; The plane's bit of the color is 0.
    not.w d1
    move.w [a5],d5
    move.w d5,d4
    and.w d1,d5
    eor.w d5,d4
    and.w d0,d4
    eor.w d4,d5
    move.w d5,[a5]
    adda.w a3,a5
    bra CountCleared
    NextToClear:
    and.w d1,[a5]
    adda.w a3,a5
    CountCleared:
    dbf d2,NextToClear
    move.w [a5],d5
    move.w d5,d4
    and.w d1,d5
    WriteLast:
    eor.w d5,d4
    and.w d7,d4
    eor.w d4,d5
    move.w d5,[a5]
    movem.l [a7]+,d2/a5
    addq.w #2,a5
    rts
    SetBits:
    move.w [a5],d5
    move.w d5,d4
    or.w d1,d5
    eor.w d5,d4
    and.w d0,d4
    eor.w d4,d5
    move.w d5,[a5]
    adda.w a3,a5
    bra CountSet
    NextToSet:
    or.w d1,[a5]
    adda.w a3,a5
    CountSet:
    dbf d2,NextToSet
    move.w [a5],d5
    move.w d5,d4
    or.w d1,d5
    bra WriteLast
.endproc

;; Draws a horizontal line, where the pattern's set bits invert all planes. It is given what <ReplaceRow> is.
;; Uses: d1, d3-d5, a0, a5
.proc InvertRow
    movem.l d2/a5,-[a7]
    move.w [a0],d1
    adda.w a1,a0
    move.w [a5],d5
    move.w d5,d4
    eor.w d1,d5
    eor.w d5,d4
    and.w d0,d4
    eor.w d4,d5
    move.w d5,[a5]
    adda.w a3,a5
    bra Count
    NextWord:
    eor.w d1,[a5]
    adda.w a3,a5
    Count:
    dbf d2,NextWord
    move.w [a5],d5
    move.w d5,d4
    eor.w d1,d5
    eor.w d5,d4
    and.w d7,d4
    eor.w d4,d5
    move.w d5,[a5]
    movem.l [a7]+,d2/a5
    addq.w #2,a5
    dbf d3,InvertRow
    rts
.endproc
