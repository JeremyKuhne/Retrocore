; retrocore: style=strict
;; TOS 1.04: DRAWING WITHOUT THE BLITTER
;;
;; The processor's versions of what the blitter draws in Tos.Screen.asm, Tos.Lines.asm and Tos.Pixels.asm: the text
;; screen's characters, its scrolling and clearing, rows and rectangles with a pattern, vertical lines, and text a byte
;; at a time. <WithoutBlitter> lists them. Tos.asm describes the system as a whole.

;; <BlitCharacter> without the blitter.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
;; Uses: d0-d7, a2, a3, a5
.proc DrawPlainCharacter
    ; D1: the planes less 1. D2: the bytes to the font's next line. D3: those to the screen's. D4: the lines less 1.
    move.w [ScreenPlanes - TextFlags,a4],d1
    subq.w #1,d1
    move.w [TextFontWidth - TextFlags,a4],d2
    move.w [FormBytes - TextFlags,a4],d3
    move.w [CellHeight - TextFlags,a4],d4
    subq.w #1,d4
    movea.l a1,a5
    NextPlane:
    movea.l a5,a3
    move.w d4,d0

    ; The plane's bits of the two colors choose a loop.
    clr.w d5
    lsr.w #1,d6
    addx.w d5,d5
    lsr.w #1,d7
    roxl.w #3,d5
    movea.l [CharacterLoops,pc,d5.w],a2
    jmp [a2]
.endproc

;; For the plane's bits of the character's color and the background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1: how the
;; plane is written.
CharacterLoops:
    Long ClearCharacter
    Long InvertCharacter
    Long CopyCharacter
    Long SetCharacter

;; Writes the font's bytes to a plane, and goes on. It takes what `DrawPlainCharacter::NextPlane` does, with a3 = the
;; plane's byte on the screen and d0 = the lines less 1.
.proc CopyCharacter
    movea.l a0,a2
    NextLine:
    move.b [a2],[a3]
    adda.w d2,a2
    adda.w d3,a3
    dbf d0,NextLine
    addq.l #2,a5
    dbf d1,DrawPlainCharacter::NextPlane
    rts
.endproc

;; Sets the character's cell in a plane.
.proc SetCharacter
    moveq #-1,d5
    bra ClearCharacter::Fill
.endproc

;; Clears the character's cell in a plane, and goes on. It takes what <CopyCharacter> does.
.proc ClearCharacter
    moveq #0,d5
    Fill:
    movea.l a0,a2
    NextLine:
    move.b d5,[a3]
    adda.w d3,a3
    dbf d0,NextLine
    addq.l #2,a5
    dbf d1,DrawPlainCharacter::NextPlane
    rts
.endproc

;; Writes the inverted bytes of the font to a plane, and goes on. It takes what <CopyCharacter> does.
.proc InvertCharacter
    movea.l a0,a2
    NextLine:
    move.b [a2],d5
    not.b d5
    move.b d5,[a3]
    adda.w d2,a2
    adda.w d3,a3
    dbf d0,NextLine
    addq.l #2,a5
    dbf d1,DrawPlainCharacter::NextPlane
    rts
.endproc

;; <ScrollUp> without the blitter.
;; In: d1 = the row that goes away; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
.proc MoveRowsUp
    move.w [LastRow - TextFlags,a4],d3
    move.w d3,d7
    sub.w d1,d7
    beq ClearLast

    ; 16 bytes at a time. In the last row there is nothing to move.
    mulu [CellHeight - TextFlags,a4],d7
    move.w [RowBytes - TextFlags,a4],d0
    mulu d0,d1
    movea.l [_v_bas_ad],a3
    adda.l d1,a3
    movea.l a3,a2
    adda.w d0,a2
    move.w [FormBytes - TextFlags,a4],d0
    lsr.w #4,d0
    mulu d0,d7
    subq.w #1,d7
    NextBytes:
    move.l [a2]+,[a3]+
    move.l [a2]+,[a3]+
    move.l [a2]+,[a3]+
    move.l [a2]+,[a3]+
    dbf d7,NextBytes
    ClearLast:
    clr.w d0
    move.w [LastColumn - TextFlags,a4],d2
    move.w d3,d1
    movea.l [ClearCellsRoutine - TextFlags,a4],a2
    jmp [a2]
.endproc

;; <ScrollDown> without the blitter, from the end of the screen on.
;; In: d1 = the row to clear; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
.proc MoveRowsDown
    move.w [LastRow - TextFlags,a4],d3
    move.w d3,d7
    sub.w d1,d7
    beq ClearFirst
    mulu [CellHeight - TextFlags,a4],d7
    move.w [RowBytes - TextFlags,a4],d0
    mulu d0,d3
    movea.l [_v_bas_ad],a2
    adda.l d3,a2
    movea.l a2,a3
    adda.w d0,a3
    move.w [FormBytes - TextFlags,a4],d0
    lsr.w #4,d0
    mulu d0,d7
    subq.w #1,d7
    NextBytes:
    move.l -[a2],-[a3]
    move.l -[a2],-[a3]
    move.l -[a2],-[a3]
    move.l -[a2],-[a3]
    dbf d7,NextBytes
    ClearFirst:
    clr.w d0
    move.w [LastColumn - TextFlags,a4],d2
    move.w d1,d3
    movea.l [ClearCellsRoutine - TextFlags,a4],a2
    jmp [a2]
.endproc

;; For a rectangle of characters, the bits to write of the first word and of the last. The number of a pair has 4 for an
;; odd first column, 2 for an odd last one, and 1 for more than one word. With one word, only the first of the pair
;; counts.
PlainCellMasks:
    .dbyt $FF00, 0
    .dbyt $FFFF, $FF00
    .dbyt $FFFF, 0
    .dbyt $FFFF, $FFFF
    .dbyt 0, 0
    .dbyt $00FF, $FF00
    .dbyt $00FF, 0
    .dbyt $00FF, $FFFF

;; <ClearCellsBetween> without the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
;; Uses: d4-d7, a2, a3, a5
.proc ClearCellsWithoutBlitter
    ; A5: the words of a line less 1.
    movem.l d0-d3/a0-a1,-[a7]
    move.w d0,d4
    move.w d2,d5
    clr.w d0
    lsr.w #1,d4
    addx.w d0,d0
    lsr.w #1,d5
    addx.w d0,d0
    sub.w d4,d5
    movea.w d5,a5
    sne d5
    add.b d5,d5
    roxl.w #3,d0
    move.w [RowBytes - TextFlags,a4],d7
    mulu d1,d7
    movea.l [_v_bas_ad],a2
    adda.l d7,a2
    move.w [ScreenPlanes - TextFlags,a4],d6
    lsr.w #1,d6

    ; The address of the first word.
    add.w d4,d4
    lsl.w d6,d4
    adda.w d4,a2
    lea [PlainCellMasks,pc,d0.w],a3

    ; The masks, each in both halves of a long.
    move.w [a3]+,d4
    move.w d4,d0
    swap d4
    move.w d0,d4
    move.w [a3]+,d5
    move.w d5,d0
    swap d5
    move.w d0,d5

    ; The bytes from a line's end to the next, and the lines.
    move.w a5,d0
    addq.w #1,d0
    add.w d0,d0
    lsl.w d6,d0
    neg.w d0
    add.w [FormBytes - TextFlags,a4],d0
    movea.w d0,a3
    sub.w d1,d3
    addq.w #1,d3
    mulu [CellHeight - TextFlags,a4],d3
    move.w d3,d7
    add.w d6,d6
    add.w d6,d6
    movea.l [ClearRoutines,pc,d6.w],a0
    move.w [TextBackColor - TextFlags,a4],d6
    jsr [a0]
    movem.l [a7]+,d0-d3/a0-a1
    rts
.endproc

;; For 1, 2 and 4 planes, how the rectangle is cleared.
ClearRoutines:
    Long ClearOnePlane
    Long ClearTwoPlanes
    Long ClearFourPlanes

;; Clears a rectangle on a screen with one plane, or sets it.
;; In: a2 = the first word; a3 = the bytes from a line's end to the next line; a5 = the words of a line less 1; d4, d5 =
;;   the bits to write of the first and the last word, in both halves; d6 = the color; d7 = the lines
;; Uses: d0, d4-d7, a2
.proc ClearOnePlane
    lsr.w #1,d6
    moveq #0,d0
    subx.w d0,d0
    bne CountSetLine
    not.w d4
    not.w d5
    bra CountLine
    ClearLine:
    and.w d4,[a2]+
    subq.w #1,d6
    bcs StepLine
    subq.w #1,d6
    bcs ClearLast
    ClearWord:
    move.w d0,[a2]+
    dbf d6,ClearWord
    ClearLast:
    and.w d5,[a2]+
    StepLine:
    adda.w a3,a2
    CountLine:
    move.w a5,d6
    dbf d7,ClearLine
    rts
    SetLine:
    or.w d4,[a2]+
    subq.w #1,d6
    bcs StepSetLine
    subq.w #1,d6
    bcs SetLast
    SetWord:
    move.w d0,[a2]+
    dbf d6,SetWord
    SetLast:
    or.w d5,[a2]+
    StepSetLine:
    adda.w a3,a2
    CountSetLine:
    move.w a5,d6
    dbf d7,SetLine
    rts
.endproc

;; <ClearOnePlane> for two planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0, d2, d4-d7, a0, a2
.proc ClearTwoPlanes
    lsr.w #1,d6
    subx.l d0,d0
    lsr.w #1,d6
    subx.w d0,d0
    movea.l d0,a0
    move.l d0,d2
    and.l d4,d0
    and.l d5,d2
    not.l d4
    not.l d5
    bra CountLine
    NextLine:
    and.l d4,[a2]
    or.l d0,[a2]+
    subq.w #1,d6
    bcs StepLine
    subq.w #1,d6
    bcs ClearLast
    NextWords:
    move.l a0,[a2]+
    dbf d6,NextWords
    ClearLast:
    and.l d5,[a2]
    or.l d2,[a2]+
    StepLine:
    adda.w a3,a2
    CountLine:
    move.w a5,d6
    dbf d7,NextLine
    rts
.endproc

;; <ClearOnePlane> for four planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0-d7, a0-a2
.proc ClearFourPlanes
    lsr.w #1,d6
    subx.l d0,d0
    lsr.w #1,d6
    subx.w d0,d0
    lsr.w #1,d6
    subx.l d1,d1
    lsr.w #1,d6
    subx.w d1,d1
    movea.l d0,a0
    move.l d0,d2
    movea.l d1,a1
    move.l d1,d3
    and.l d4,d0
    and.l d4,d1
    and.l d5,d2
    and.l d5,d3
    not.l d4
    not.l d5
    bra CountLine
    NextLine:
    and.l d4,[a2]
    or.l d0,[a2]+
    and.l d4,[a2]
    or.l d1,[a2]+
    subq.w #1,d6
    bcs StepLine
    subq.w #1,d6
    bcs ClearLast
    NextWords:
    move.l a0,[a2]+
    move.l a1,[a2]+
    dbf d6,NextWords
    ClearLast:
    and.l d5,[a2]
    or.l d2,[a2]+
    and.l d5,[a2]
    or.l d3,[a2]+
    StepLine:
    adda.w a3,a2
    CountLine:
    move.w a5,d6
    dbf d7,NextLine
    rts
.endproc

;; <BlitRow> without the blitter. It takes what <BlitRow> does.
;; Uses: d0-d7, a0-a5
.proc DrawPlainRow
    movea.l [_v_bas_ad],a1
    muls [LineBytes - ScreenPlanes,a4],d5
    adda.l d5,a1
    movea.w d0,a2
    move.w [0,a4],d7
    move.w d7,d0
    add.w d0,d0
    muls d0,d1
    adda.l d1,a1
    subq.w #1,d7
    lea [ColorBit0 - ScreenPlanes,a4],a3
    move.w [WriteMode - ScreenPlanes,a4],d1
    add.w d1,d1
    lea [PatternRoutines,pc,d1.w],a5
    adda.w [a5],a5
    jmp [a5]
.endproc

;; For each of <WriteModes>, the routine that draws a line of a pattern, as the distance from the entry.
PatternRoutines:
    .dbyt ReplacePattern - PatternRoutines
    .dbyt DrawPattern - PatternRoutines - 2
    .dbyt InvertPattern - PatternRoutines - 4
    .dbyt DrawInvertedPattern - PatternRoutines - 6

;; <BlitRectangle> without the blitter: line by line. It takes what <BlitRectangle> does.
;; Uses: d0-d7, a0-a5
.proc FillPlainRectangle
    link a6,#-20
    move.w [WriteMode - ScreenPlanes,a2],d2
    add.w d2,d2
    lea [PatternRoutines,pc,d2.w],a5
    adda.w [a5],a5
    sub.w d5,d7
    movea.l [_v_bas_ad],a1
    move.w [LineBytes - ScreenPlanes,a2],d2
    muls d5,d2
    adda.l d2,a1
    move.w [0,a2],d2
    muls d2,d0
    add.l d0,d0
    adda.l d0,a1
    move.w d2,d0
    add.w d0,d0
    subq.w #1,d2

    ; What each line starts with goes into the frame, from its end down: the planes less 1, the words less 1,
    ; <ColorBit0>'s address, the bytes to the next line, the place in the pattern, its last place, its address, and the
    ; lines less 1.
    move.w d2,-[a6]
    move.w d1,-[a6]
    lea [ColorBit0 - ScreenPlanes,a2],a3
    move.l a3,-[a6]
    move.w [FormBytes - ScreenPlanes,a2],d3
    sub.w d0,d3
    move.w d3,-[a6]
    move.w [PatternMask - ScreenPlanes,a2],d3
    and.w d3,d5
    add.w d5,d5
    move.w d5,-[a6]
    add.w d3,d3
    move.w d3,-[a6]
    movea.l [PatternPlace - ScreenPlanes,a2],a0
    move.l a0,-[a6]
    adda.w d5,a0
    move.w d7,-[a6]
    move.w d2,d7
    move.w d1,d2

    ; The bytes from a plane's pattern to the next one's.
    moveq #0,d1
    tst.w [PatternPlanes - ScreenPlanes,a2]
    beq SetPlaneStep
    moveq #32,d1
    SetPlaneStep:
    movea.l d1,a2
    NextLine:
    jsr [a5]

    ; A6 goes through the frame. After the pattern's last line comes its first one.
    subq.w #1,[a6]+
    bcs Return
    movea.l [a6]+,a0
    move.w [a6]+,d1
    move.w [a6],d3
    addq.w #2,d3
    cmp.w d1,d3
    ble SetPatternPlace
    clr.w d3
    SetPatternPlace:
    move.w d3,[a6]+
    adda.w d3,a0
    adda.w [a6]+,a1
    movea.l [a6]+,a3
    move.w [a6]+,d2
    move.w [a6]+,d7
    lea [-$14,a6],a6
    bra NextLine
    Return:
    lea [$12,a6],a6
    unlk a6
    rts
.endproc

;; Inverts the pixels of a line where the pattern has set bits, in all planes.
;; In: a0 = the pattern's word; a1 = the line's first word; a2 = the bytes to the next plane's pattern; a3 = where the
;;   plane's bits of the color are; d0 = the bytes from a word to the next of the same plane; d2 = the words less 1; d4,
;;   d6 = the bits to write of the first and the last word; d7 = the planes less 1
;; Out: a1 = the first word after the line's first one in all planes; a3 = after the bits that were read
;; Uses: d1, d3, d5, d7, a0, a4
.proc InvertPattern
    movea.l a1,a4
    move.w d2,d5
    move.w [a0],d3
    adda.w a2,a0
    move.w d4,d1
    and.w d3,d1
    eor.w d1,[a1]+
    subq.w #1,d5
    bcs CountPlane
    subq.w #1,d5
    bcs DrawLast
    NextWord:
    adda.w d0,a4
    eor.w d3,[a4]
    dbf d5,NextWord
    DrawLast:
    move.w d6,d1
    and.w d3,d1
    adda.w d0,a4
    eor.w d1,[a4]
    CountPlane:
    dbf d7,InvertPattern
    rts
.endproc

;; Draws a line of a pattern: its set bits in the color, and the others in the background's. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
.proc ReplacePattern
    not.w d4
    not.w d6
    NextPlane:
    movea.l a1,a4
    move.w d2,d5
    move.w [a0],d3
    adda.w a2,a0
    tst.w [a3]+
    bne HasColor
    move.w d4,d1
    and.w d1,[a1]+
    subq.w #1,d5
    bcs CountPlane
    subq.w #1,d5
    bcs ClearLast
    clr.w d1
    ClearWord:
    adda.w d0,a4
    move.w d1,[a4]
    dbf d5,ClearWord
    ClearLast:
    move.w d6,d1
    adda.w d0,a4
    and.w d1,[a4]
    CountPlane:
    dbf d7,NextPlane
    not.w d4
    not.w d6
    rts
    HasColor:
    move.w [a4],d1
    eor.w d3,d1
    and.w d4,d1
    eor.w d3,d1
    move.w d1,[a1]+
    subq.w #1,d5
    bcs CountColorPlane
    subq.w #1,d5
    bcs CopyLast
    CopyWord:
    adda.w d0,a4
    move.w d3,[a4]
    dbf d5,CopyWord
    CopyLast:
    adda.w d0,a4
    move.w [a4],d1
    eor.w d3,d1
    and.w d6,d1
    eor.w d3,d1
    move.w d1,[a4]
    CountColorPlane:
    dbf d7,NextPlane
    not.w d4
    not.w d6
    rts
.endproc

;; Draws a line of a pattern: its set bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
.proc DrawPattern
    movea.l a1,a4
    move.w d2,d5
    move.w [a0],d3
    adda.w a2,a0
    tst.w [a3]+
    bne HasColor
    not.w d3
    bsr ClearPattern
    dbf d7,DrawPattern
    rts
    HasColor:
    bsr SetPattern
    dbf d7,DrawPattern
    rts
.endproc

;; Draws a line of a pattern: its clear bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
.proc DrawInvertedPattern
    movea.l a1,a4
    move.w d2,d5
    move.w [a0],d3
    adda.w a2,a0
    tst.w [a3]+
    bne HasColor
    bsr ClearPattern
    dbf d7,DrawInvertedPattern
    rts
    HasColor:
    not.w d3
    bsr SetPattern
    dbf d7,DrawInvertedPattern
    rts
.endproc

;; Clears the pixels of a line in one plane where a pattern has clear bits.
;; In: a1, a4 = the line's first word; d3 = the pattern's word; d5 = the words less 1; the rest as for <InvertPattern>
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
.proc ClearPattern
    move.w d4,d1
    not.w d1
    or.w d3,d1
    and.w d1,[a1]+
    dbf d5,GoOn
    rts
    GoOn:
    subq.w #1,d5
    bcs DrawLast
    NextWord:
    adda.w d0,a4
    and.w d3,[a4]
    dbf d5,NextWord
    DrawLast:
    move.w d6,d1
    not.w d1
    or.w d3,d1
    adda.w d0,a4
    and.w d1,[a4]
    rts
.endproc

;; Sets the pixels of a line in one plane where a pattern has set bits. It takes what <ClearPattern> does.
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
.proc SetPattern
    move.w d4,d1
    and.w d3,d1
    or.w d1,[a1]+
    dbf d5,GoOn
    rts
    GoOn:
    subq.w #1,d5
    bcs DrawLast
    NextWord:
    adda.w d0,a4
    or.w d3,[a4]
    dbf d5,NextWord
    DrawLast:
    move.w d6,d1
    and.w d3,d1
    adda.w d0,a4
    or.w d1,[a4]
    rts
.endproc

;; <BlitVerticalLine> without the blitter, on a screen of up to eight planes. <MakePixelRoutine>'s routine sets a pixel
;; to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
.proc DrawPlainVerticalLine
    lea [-$14,a7],a7
    move.w [0,a4],d3
    cmp.w #8,d3
    bhi.w Return
    cmp.w [WriteMode - ScreenPlanes,a4],d0
    beq GetPlace
    movea.l a7,a2
    bsr.w MakePixelRoutine
    GetPlace:
    move.w [0,a4],d0
    add.w d0,d0
    movea.l [_v_bas_ad],a5
    asr.w #4,d6
    muls d0,d6
    adda.l d6,a5
    move.w [LineBytes - ScreenPlanes,a4],d1
    move.w d1,d6
    muls d5,d6
    adda.l d6,a5
    move.w [FormBytes - ScreenPlanes,a4],d1
    sub.w d5,d7
    bge GetSteps
    neg.w d1
    neg.w d7

    ; A0 is the way to the next line from a line's start, and A1 that from after its planes.
    GetSteps:
    movea.w d1,a0
    sub.w d0,d1
    movea.w d1,a1
    moveq #15,d5
    not.w d4
    and.w d5,d4
    clr.w d1
    bset d4,d1

    ; With exclusive or, the last pixel may be left out.
    move.w [WriteMode - ScreenPlanes,a4],d6
    lsl.w #2,d6
    cmp.w #4 * WriteModes::INVERT,d6
    bne TurnMask
    tst.w [IsLastLine - ScreenPlanes,a4]
    bne TurnMask
    subq.w #1,d7

    ; The pattern goes on where this line ends.
    TurnMask:
    move.w [LineMask - ScreenPlanes,a4],d2
    move.w d2,d3
    move.w d7,d4
    addq.w #1,d4
    and.w d5,d4
    rol.w d4,d3
    move.w d3,[LineMask - ScreenPlanes,a4]

    ; A3 is what follows the pixel's instructions, and A4 the first of them that are needed for the planes.
    move.l [VerticalLoops,pc,d6.w],d6
    lea [VerticalLoops,pc,d6.w],a3
    movea.l a3,a4
    suba.w d0,a4
    move.w d1,d0
    not.w d0
    swap d6
    jmp [VerticalLoops,pc,d6.w]
    Return:
    lea [$14,a7],a7
    rts
.endproc

;; For each of <WriteModes>, the loop and the end of its instructions for each plane, as distances from here.
VerticalLoops:
    .dbyt VerticalReplace - VerticalLoops
    .dbyt VerticalReplace::Step - VerticalLoops
    .dbyt VerticalTransparent - VerticalLoops
    .dbyt VerticalTransparent::Step - VerticalLoops
    .dbyt VerticalInvert - VerticalLoops
    .dbyt VerticalInvert::Step - VerticalLoops
    .dbyt VerticalReverse - VerticalLoops
    .dbyt VerticalTransparent::Step - VerticalLoops

;; Draws a vertical line, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d7 = the pixels less 1; a1 = the
;;   bytes from after a line's planes to the next line; a2 = <MakePixelRoutine>'s routine; a3 = `VerticalReplace::Step`,
;;   where that goes on; a4 = the last instructions before `VerticalReplace::Step`, one for each plane; a5 = the pixel's
;;   word in plane 0
;; Uses: d2, d7, a5
.proc VerticalReplace
    rol.w #1,d2
    bcc Clear
    jmp [a2]
    Clear:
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
    adda.w a1,a5
    dbf d7,VerticalReplace
    bra DrawPlainVerticalLine::Return
.endproc

;; As <VerticalTransparent>, with the pattern's clear bits in the color.
.proc VerticalReverse
    not.w d2
    ; It goes on in <VerticalTransparent>.
.endproc

;; Draws a vertical line, with the pattern's set bits in the color, where the others change nothing. It is given what
;; <VerticalReplace> is, but with its own `Step` in A3, without A4, and in A0 the bytes from a line to the next.
.proc VerticalTransparent
    rol.w #1,d2
    bcc Skip
    jmp [a2]
    Step:
    adda.w a1,a5
    dbf d7,VerticalTransparent
    bra DrawPlainVerticalLine::Return
    Skip:
    adda.w a0,a5
    dbf d7,VerticalTransparent
    bra DrawPlainVerticalLine::Return
.endproc

;; Draws a vertical line, where the pattern's set bits invert all planes. It is given what <VerticalTransparent> is, but
;; for D0 and A2, and A4 as <VerticalReplace> has it.
.proc VerticalInvert
    rol.w #1,d2
    bcc Skip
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
    adda.w a1,a5
    dbf d7,VerticalInvert
    bra DrawPlainVerticalLine::Return
    Skip:
    adda.w a0,a5
    dbf d7,VerticalInvert
    bra DrawPlainVerticalLine::Return
.endproc

;; <BlitFastText> without the blitter. It takes what <BlitFastText> does.
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
.proc DrawPlainFastText
    ; A0: the font's picture. A1: the byte on the screen. A2: the characters. D0: the bytes to the picture's next line.
    ; D1: those to the screen's. D3: the height less 1. D4: twice <WriteMode>.
    move.l a6,-[a7]
    muls [LineBytes - FontData,a5],d1

    ; The byte: the word's number times the planes, twice, and 1 for a right one.
    asr.w #4,d0
    subx.w d4,d4
    muls [ScreenPlanes - FontData,a5],d0
    add.w d4,d4
    addx.l d0,d0
    movea.l [_v_bas_ad],a1
    adda.l d0,a1
    adda.l d1,a1
    movea.l [a5]+,a0
    move.w [a5],d0
    movea.l [IntegerInput - FontBytes,a5],a2
    move.w [FormBytes - FontBytes,a5],d1
    move.w [WriteMode - FontBytes,a5],d4
    add.w d4,d4

    ; Without any lines this returns with two registers still on the stack, and so not to where it should.
    dbf d3,CountCharacter
    rts
    NextCharacter:
    move.l a1,-[a7]
    move.w [a2]+,d5
    lea [0,a0,d5.w],a3
    move.w [TextFront - FontBytes,a5],d6
    move.w [ScreenPlanes - FontBytes,a5],d5
    bra CountPlane

    ; The loop by the way to draw and the plane's bit of the color.
    NextPlane:
    move.w d4,d7
    ror.w #1,d6
    bcc GoToLoop
    addq.w #8,d7
    GoToLoop:
    move.w [FastTextLoops,pc,d7.w],d7
    jmp [FastTextLoops,pc,d7.w]
    StepPlane:
    addq.l #2,a1
    CountPlane:
    dbf d5,NextPlane

    ; The next character's byte: the word's other one, or the first after all planes of this word.
    movea.l [a7]+,a1
    addq.l #1,a1
    move.l a1,d7
    btst #0,d7
    bne CountCharacter
    move.w [ScreenPlanes - FontBytes,a5],d7
    subq.w #1,d7
    add.w d7,d7
    adda.w d7,a1
    CountCharacter:
    dbf d2,NextCharacter
    moveq #1,d0
    movea.l [a7]+,a6
    movea.l [a7]+,a5
    rts
.endproc

;; For each of <WriteModes>, the loops for a plane whose bit of the color is 0, and then those for one with 1, as
;; distances from here.
FastTextLoops:
    .dbyt FastClear - FastTextLoops
    .dbyt FastErase - FastTextLoops
    .dbyt FastInvert - FastTextLoops
    .dbyt FastEraseOthers - FastTextLoops
    .dbyt FastCopy - FastTextLoops
    .dbyt FastSet - FastTextLoops
    .dbyt FastInvert - FastTextLoops
    .dbyt FastSetOthers - FastTextLoops

;; Copies a character to a plane, and goes on.
;; In: a1 = the byte on the screen; a3 = the character's first byte in the font; d0, d1 = the bytes to their next lines;
;;   d3 = the lines less 1
;; Uses: d7, a4, a6
.proc FastCopy
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    bra DrawPlainFastText::StepPlane
.endproc

;; Clears a character's cell in a plane, and goes on. It takes what <FastCopy> does.
.proc FastClear
    movea.l a1,a6
    move.w d3,d7
    NextLine:
    clr.b [a6]
    adda.w d1,a6
    dbf d7,NextLine
    bra DrawPlainFastText::StepPlane
.endproc

;; Clears a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastErase
    ; D2's high word keeps its low one.
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    not.b d2
    and.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra DrawPlainFastText::StepPlane
.endproc

;; Sets a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastSet
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    or.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Clears a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastEraseOthers
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    and.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Sets a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastSetOthers
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    not.b d2
    or.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Inverts a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastInvert
    swap d2
    movea.l a3,a4
    movea.l a1,a6
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    eor.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc
