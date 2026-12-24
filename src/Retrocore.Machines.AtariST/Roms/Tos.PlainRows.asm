; retrocore: style=strict
;; TOS: ROWS AND RECTANGLES WITHOUT THE BLITTER
;;
;; The processor's versions of what the blitter draws in Tos.Lines.asm: rows and rectangles with a pattern. Tos.asm
;; describes the system as a whole.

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
