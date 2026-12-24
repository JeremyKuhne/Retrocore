; retrocore: style=strict
;; TOS: UPRIGHT LINES WITHOUT THE BLITTER
;;
;; The processor's version of <BlitVerticalLine>. Tos.asm describes the system as a whole.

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
