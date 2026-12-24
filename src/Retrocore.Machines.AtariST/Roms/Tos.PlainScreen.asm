; retrocore: style=strict
;; TOS: THE TEXT SCREEN WITHOUT THE BLITTER
;;
;; The processor's versions of what the blitter draws in Tos.Screen.asm: the text screen's characters, its scrolling and
;; clearing. <WithoutBlitter> lists them and those of Tos.PlainRows.asm, Tos.PlainLines.asm and Tos.PlainFastText.asm.
;; Tos.asm describes the system as a whole.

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
    .if TOS_VERSION < $104
    adda.w d1,a3
    .else
    adda.l d1,a3
    .endif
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
    .if TOS_VERSION < $104
    adda.w d3,a2
    .else
    adda.l d3,a2
    .endif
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
    .if TOS_VERSION < $104
    nop
    ; Nothing comes here.
    .endif
.endproc
