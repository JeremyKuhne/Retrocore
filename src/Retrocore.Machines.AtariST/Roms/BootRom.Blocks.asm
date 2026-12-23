; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: COPYING BLOCKS OF DOTS
;;
;; <CopyBlock>, which copies a rectangle of dots between any two places in memory, such as a bitmap and the screen. Each
;; can have its planes in any order, and its first column anywhere in a word. A pattern can mask the source, and two
;; colors choose an operation (<Raster>) for each plane. BootRom.asm describes the program as a whole.
;;
;; A line's words are read one after the other and shifted to the target's place in a word by a routine that suits the
;; shift and the direction, and each goes to the operation's routine, which writes it. The routines don't return but
;; jump to one another: A2 has the operation's, A4 the one that reads a line's first word, and A3 the one that reads the
;; next words, or that ends a line with a single word. The other registers in these routines are:
;;
;; - A0 and A1: the addresses in the source and the target; D2 and D3: the distances to their next words.
;; - D0: the source's word for the target, D1: the source's words read last, with the last one in the high half.
;; - D4: how far to shift. D5: in the low half the words left in the line, in the high half the lines left.
;; - D6: the masks for a line's first word (low half) and last word (high half), ones where the target changes.
;; - D7: the pattern's word, and in the high half its place in the pattern.

;; Copies a block of dots, as the line A call `BITBLT` does in TOS.
;; In: A6 = the address of the block's parameters (<Blit>)
;; Out: A6 = the address after them
.proc CopyBlock
    adda.w #BLOCK,a6

    ; The last columns and lines.
    move.w [Blit::SOURCE_X - BLOCK,a6],d0
    move.w [Blit::SOURCE_Y - BLOCK,a6],d5
    move.w [Blit::TARGET_X - BLOCK,a6],d2
    move.w [Blit::TARGET_Y - BLOCK,a6],d7
    move.w d0,d4
    move.w d2,d6
    move.w [Blit::HEIGHT - BLOCK,a6],d1
    subq.w #1,d1
    add.w d1,d5
    add.w d1,d7
    move.w [Blit::WIDTH - BLOCK,a6],d1
    subq.w #1,d1
    add.w d1,d4
    add.w d1,d6
    move.w d4,[Blit::SOURCE_LAST_X - BLOCK,a6]
    move.w d5,[Blit::SOURCE_LAST_Y - BLOCK,a6]
    move.w d6,[Blit::TARGET_LAST_X - BLOCK,a6]
    move.w d7,[Blit::TARGET_LAST_Y - BLOCK,a6]

    ; The first and last columns' places in their words, and the words in a line less one: D6 for the target and D4 for
    ; the source.
    moveq #WORD_DOTS - 1,d5
    move.w d0,d1
    and.w d5,d1
    move.w d2,d3
    and.w d5,d3
    lsr.w #4,d0
    lsr.w #4,d2
    lsr.w #4,d4
    lsr.w #4,d6
    sub.w d0,d4
    sub.w d2,d6
    move.w d4,d5
    sub.w d6,d5
    sub.w d3,d1
    move.w d6,d0
    subq.w #1,d0
    move.w d0,[Blit::INNER_WORDS - BLOCK,a6]

    ; The case for the tables: the source has a word more in each line than the target, or one less.
    and.w #1,d5

    ; D5 becomes the case: bit 3 the word more or less, bit 0 a shift to the right, bit 1 a shift of eight or more, done
    ; as one the other way, and bit 2 the way from the end to the start.
    lsl.w #3,d5
    move.w d4,d7
    move.w d1,d4
    move.w d1,d2
    tst.w d4
    bgt HasShift
    beq HasCase
    neg.w d4
    addq.w #1,d5
    HasShift:
    cmp.w #LONG_SHIFT,d4
    blt HasCase
    addq.w #2,d5
    neg.w d4
    add.w #WORD_DOTS,d4

    ; The addresses of the first words, and the bytes from a line's end to the start of the next.
    HasCase:
    move.w [Blit::SOURCE_X - BLOCK,a6],d0
    move.w [Blit::SOURCE_Y - BLOCK,a6],d1
    bsr.w FindSource
    mulu [Blit::SOURCE_WORD - BLOCK,a6],d7
    sub.w d3,d7
    move.w [Blit::TARGET_X - BLOCK,a6],d0
    move.w [Blit::TARGET_Y - BLOCK,a6],d1
    move.w d1,[Blit::PATTERN_OFFSET - BLOCK,a6]
    bsr.w FindTarget
    mulu [Blit::TARGET_WORD - BLOCK,a6],d6
    sub.w d3,d6

    ; If the target is after the source, the copy goes from the end to the start, in case the two overlap.
    cmpa.l a1,a0
    bhi Forward
    bne Backward
    tst.w d2
    bge Forward
    Backward:
    addq.w #4,d5
    move.w [Blit::SOURCE_LAST_X - BLOCK,a6],d0
    move.w [Blit::SOURCE_LAST_Y - BLOCK,a6],d1
    bsr.w FindSource
    move.w [Blit::TARGET_LAST_X - BLOCK,a6],d0
    move.w [Blit::TARGET_LAST_Y - BLOCK,a6],d1
    move.w d1,[Blit::PATTERN_OFFSET - BLOCK,a6]
    bsr.w FindTarget
    neg.w [Blit::PATTERN_LINE - BLOCK,a6]
    bra HasDirection
    Forward:
    neg.w d7
    neg.w d6
    HasDirection:
    move.w d7,[Blit::SOURCE_WRAP - BLOCK,a6]
    move.w d6,[Blit::TARGET_WRAP - BLOCK,a6]
    bsr.w MakeMasks
    move.w [Blit::SOURCE_WORD - BLOCK,a6],d2
    move.w [Blit::TARGET_WORD - BLOCK,a6],d3
    btst #2,d5
    beq HasMasks
    swap d6
    neg.w d2
    neg.w d3

    ; The routines that read the source.
    HasMasks:
    move.l a0,[Blit::SOURCE_START - BLOCK,a6]
    move.l a1,[Blit::TARGET_START - BLOCK,a6]
    asl.w #CASE_SHIFT,d5
    movea.l [LineReaders + 4,pc,d5.w],a3
    movea.l [LineReaders,pc,d5.w],a4
    tst.w [Blit::INNER_WORDS - BLOCK,a6]
    bge.w CopyPlanes

    ; A line with one word needs both masks at once, and then its own routines when the source has one word too.
    move.l d6,d0
    swap d0
    and.w d0,d6
    lea [EndWordLine],a3
    btst #CASE_SHIFT + 3,d5
    bne.w CopyPlanes
    lsr.w #1,d5
    and.w #$0C,d5
    movea.l [WordReaders,pc,d5.w],a4
    bra.w CopyPlanes
.endproc

;; The routines for a line of one word from a source of one word: by the two lowest bits of the case, a shift to the
;; right and one of eight or more.
WordReaders:
    Long ReadWordLeft
    Long ReadWordRight
    Long ReadWordRight
    Long ReadWordLeft

;; The two routines for a case of <LineReaders>.
;; Parameters:
;;   first = the routine for a line's first word
;;   next = the routine for each word after it
.macro LineReader first, next
    Long first
    Long next
.endmacro

;; The routines for a line, by the case: the one for its first word, and the one for the next. The last eight are for a
;; source that has another number of words in a line than the target.
LineReaders:
    LineReader StartForwardLeft, NextForwardLeftShort
    LineReader StartForwardRight::WithOneWord, NextForwardRight
    LineReader StartForwardRight, NextForwardRightShort
    LineReader StartForwardLeft::WithOneWord, NextForwardLeft
    LineReader StartBackwardLeft::WithOneWord, NextBackwardLeft
    LineReader StartBackwardRight, NextBackwardRightShort
    LineReader StartBackwardRight::WithOneWord, NextBackwardRight
    LineReader StartBackwardLeft, NextBackwardLeftShort
    LineReader StartForwardLeft, NextForwardLeft
    LineReader StartForwardRight::WithOneWord, NextForwardRightShort
    LineReader StartForwardRight, NextForwardRight
    LineReader StartForwardLeft::WithOneWord, NextForwardLeftShort
    LineReader StartBackwardLeft, NextBackwardLeft
    LineReader StartBackwardRight::WithOneWord, NextBackwardRightShort
    LineReader StartBackwardRight, NextBackwardRight
    LineReader StartBackwardLeft::WithOneWord, NextBackwardLeftShort

;; The rest of <CopyBlock>: copies the block a plane at a time.
;; In: A6 = the end of the block's parameters; A3, A4 = the routines from <LineReaders> or <WordReaders>, or
;;   <EndWordLine> in A3 for lines of one word; D2-D4, D6 = as the routines need them
.proc CopyPlanes
    tst.l [Blit::PATTERN - BLOCK,a6]
    beq NextPlane

    ; With a pattern, its routine goes before the one that reads a line's first word.
    lea [ReadPattern],a5
    exg a5,a4
    move.w [Blit::PATTERN_LINE - BLOCK,a6],d0
    bge HasStep
    neg.w d0
    HasStep:
    mulu [Blit::PATTERN_OFFSET - BLOCK,a6],d0
    move.w d0,[Blit::PATTERN_OFFSET - BLOCK,a6]

    ; The next plane: the two colors' bits choose the operation.
    NextPlane:
    clr.w d0
    lsr [Blit::FIRST_COLOR - BLOCK,a6]
    addx.w d0,d0
    lsr [Blit::SECOND_COLOR - BLOCK,a6]
    addx.w d0,d0
    move.b [Blit::OPERATIONS - BLOCK,a6,d0.w],d0
    move.w d0,d1
    lsl.w #2,d1
    movea.l [RasterRoutines,pc,d1.w],a2
    move.w [Blit::HEIGHT - BLOCK,a6],d5
    swap d5
    move.w [Blit::INNER_WORDS - BLOCK,a6],d5

    ; An operation without a source needs no reading.
    move.w #SOURCELESS,d1
    btst d0,d1
    bne.w FillPlane
    tst.l [Blit::PATTERN - BLOCK,a6]
    beq CopyPlane
    lea [RasterPart::WHOLE_PATTERN,a2],a2
    move.w [Blit::PATTERN_OFFSET - BLOCK,a6],d7
    swap d7
    CopyPlane:
    jsr [a4]
    PlaneDone:
    subq.w #1,[Blit::PLANES - BLOCK,a6]
    beq Done

    ; The addresses of the next plane.
    movea.l [Blit::SOURCE_START - BLOCK,a6],a0
    adda.w [Blit::SOURCE_PLANE - BLOCK,a6],a0
    move.l a0,[Blit::SOURCE_START - BLOCK,a6]
    movea.l [Blit::TARGET_START - BLOCK,a6],a1
    adda.w [Blit::TARGET_PLANE - BLOCK,a6],a1
    move.l a1,[Blit::TARGET_START - BLOCK,a6]
    move.l [Blit::PATTERN - BLOCK,a6],d0
    beq NextPlane
    movea.l d0,a2
    adda.w [Blit::PATTERN_PLANE - BLOCK,a6],a2
    move.l a2,[Blit::PATTERN - BLOCK,a6]
    bra NextPlane
    Done:
    rts
.endproc

;; The routines of the operations, by <Raster>'s numbers. Six of them have one; the others have the address of
;; <RasterClear>'s first instruction.
RasterRoutines:
    Long RasterClear::Whole
    Long RasterClear
    Long RasterClear
    Long RasterReplace::Whole
    Long RasterErase::Whole
    Long RasterClear
    Long RasterClear
    Long RasterPaint::Whole
    Long RasterClear
    Long RasterClear
    Long RasterClear
    Long RasterClear
    Long RasterInverse::Whole
    Long RasterClear
    Long RasterClear
    Long RasterSet::Whole

;; Does an operation that needs no source for a plane. One of them, 5, leaves the target as it is.
.proc FillPlane
    cmp.w #Raster::KEEP,d0
    beq CopyPlanes::PlaneDone
    movem.l a3-a4,-[a7]
    lea [FillFirst],a4
    lea [FillNext],a3
    tst.w d5
    bge HasReaders
    lea [EndFillWordLine],a3
    HasReaders:
    jsr [a4]
    movem.l [a7]+,a3-a4
    bra.w CopyPlanes::PlaneDone
.endproc

;; Makes the masks for a line's first and last word.
;; Out: D6 = the mask for the first word in the low half, and for the last word in the high half
.proc MakeMasks
    move.w [Blit::TARGET_LAST_X - BLOCK,a6],d0
    and.w #WORD_DOTS - 1,d0
    add.w d0,d0
    move.w [LastMasks,pc,d0.w],d6
    swap d6
    move.w [Blit::TARGET_X - BLOCK,a6],d0
    and.w #WORD_DOTS - 1,d0
    add.w d0,d0
    move.w [LineMasks,pc,d0.w],d6
    not.w d6
    rts
.endproc

;; <LastMasks> from one entry earlier: the ones of the dots before a column. The mask of a first word is an entry's
;; opposite.
LineMasks:
    .dbyt 0

;; The ones of the dots up to a column.
LastMasks:
    .dbyt $8000, $C000, $E000, $F000, $F800, $FC00, $FE00, $FF00
    .dbyt $FF80, $FFC0, $FFE0, $FFF0, $FFF8, $FFFC, $FFFE, $FFFF

;; Finds the word of the source that has a dot.
;; In: D0 = the column; D1 = the line
;; Out: A0 = the word's address; D3 = the bytes of a line
.proc FindSource
    movea.l [Blit::SOURCE - BLOCK,a6],a0
    move.w [Blit::SOURCE_LINE - BLOCK,a6],d3
    lsr.w #4,d0
    mulu [Blit::SOURCE_WORD - BLOCK,a6],d0
    mulu d3,d1
    add.w d0,d1
    adda.w d1,a0
    rts
.endproc

;; Finds the word of the target that has a dot.
;; In: D0 = the column; D1 = the line
;; Out: A1 = the word's address; D3 = the bytes of a line
.proc FindTarget
    movea.l [Blit::TARGET - BLOCK,a6],a1
    move.w [Blit::TARGET_LINE - BLOCK,a6],d3
    lsr.w #4,d0
    mulu [Blit::TARGET_WORD - BLOCK,a6],d0
    mulu d3,d1
    add.w d0,d1
    adda.w d1,a1
    rts
.endproc

    ; A nop, to begin the next routine at a multiple of four.
    .dbyt $4E71

;; Reads the pattern's word for a line, before the line's first word.
;; Out: D7 = the pattern's word
.proc ReadPattern
    swap d7
    move.w d7,d0
    add.w [Blit::PATTERN_LINE - BLOCK,a6],d7
    swap d7
    and.w [Blit::PATTERN_MASK - BLOCK,a6],d0
    move.l a6,d1
    movea.l [Blit::PATTERN - BLOCK,a6],a6
    move.w [0,a6,d0.w],d7
    movea.l d1,a6
    jmp [a5]
.endproc

;; Reads a line's only word, for a shift to the left.
.proc ReadWordLeft
    move.w [a0],d0
    rol.w d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads a line's only word, for a shift to the right.
.proc ReadWordRight
    move.w [a0],d0
    ror.w d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads the first two words of a line, from the end to the start, for a shift to the right.
.proc StartBackwardRight
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    ; The start for a line whose first word needs only one of the source.
    WithOneWord:
    move.w [a0],d0
    swap d0
    move.l d0,d1
    ror.l d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads the first two words of a line, from the end to the start, for a shift to the left.
.proc StartBackwardLeft
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    ; The start for a line whose first word needs only one of the source.
    WithOneWord:
    move.w [a0],d0
    move.l d0,d1
    swap d1
    rol.l d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads the first two words of a line, from the start to the end, for a shift to the right.
.proc StartForwardRight
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    ; The start for a line whose first word needs only one of the source.
    WithOneWord:
    move.w [a0],d0
    move.l d0,d1
    swap d1
    ror.l d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads the first two words of a line, from the start to the end, for a shift to the left.
.proc StartForwardLeft
    move.w [a0],d0
    adda.w d2,a0
    swap d0
    ; The start for a line whose first word needs only one of the source.
    WithOneWord:
    move.w [a0],d0
    swap d0
    move.l d0,d1
    rol.l d4,d0
    jmp [RasterPart::FIRST,a2]
.endproc

;; Reads a line's next word, from the end to the start, for a shift to the right.
.proc ReadBackwardRight
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    swap d0
    move.l d0,d1
    ror.l d4,d0
    jmp [a2]
.endproc

;; Reads a line's next word, from the end to the start, for a shift to the left.
.proc ReadBackwardLeft
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    move.l d0,d1
    swap d1
    rol.l d4,d0
    jmp [a2]
.endproc

;; Reads a line's next word, from the start to the end, for a shift to the right.
.proc ReadForwardRight
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    move.l d0,d1
    swap d1
    ror.l d4,d0
    jmp [a2]
.endproc

;; Reads a line's next word, from the start to the end, for a shift to the left.
.proc ReadForwardLeft
    adda.w d2,a0
    adda.w d3,a1
    move.l d1,d0
    move.w [a0],d0
    swap d0
    move.l d0,d1
    rol.l d4,d0
    jmp [a2]
.endproc

;; Goes on in a line whose last word needs one more of the source, for <ReadBackwardRight>.
.proc NextBackwardRight
    dbf d5,ReadBackwardRight
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    ror.l d4,d0
    bra WriteOtherHalf
.endproc

;; Goes on in a line whose last word needs one more of the source, for <ReadBackwardLeft>.
.proc NextBackwardLeft
    dbf d5,ReadBackwardLeft
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    rol.l d4,d0
    bra WriteLast
.endproc

;; Goes on in a line whose last word needs one more of the source, for <ReadForwardRight>.
.proc NextForwardRight
    dbf d5,ReadForwardRight
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    ror.l d4,d0
    bra WriteLast
.endproc

;; Goes on in a line whose last word needs one more of the source, for <ReadForwardLeft>.
.proc NextForwardLeft
    dbf d5,ReadForwardLeft
    adda.w d2,a0
    move.l d1,d0
    move.w [a0],d0
    rol.l d4,d0
    bra WriteOtherHalf
.endproc

;; Goes on in a line whose last word needs no more of the source, for <ReadBackwardRight>.
.proc NextBackwardRightShort
    dbf d5,ReadBackwardRight
    bra WriteOtherHalf
.endproc

;; Goes on in a line whose last word needs no more of the source, for <ReadBackwardLeft>.
.proc NextBackwardLeftShort
    dbf d5,ReadBackwardLeft
    bra WriteOtherHalf
.endproc

;; Goes on in a line whose last word needs no more of the source, for <ReadForwardRight>.
.proc NextForwardRightShort
    dbf d5,ReadForwardRight
    bra WriteOtherHalf
.endproc

;; Goes on in a line whose last word needs no more of the source, for <ReadForwardLeft>.
.proc NextForwardLeftShort
    dbf d5,ReadForwardLeft
    ; Falls into WriteOtherHalf.
.endproc

;; Has a line's last word written: the one in the high half of D0.
.proc WriteOtherHalf
    swap d0
    ; Falls into WriteLast.
.endproc

;; Has a line's last word written, from D0.
.proc WriteLast
    adda.w d3,a1
    swap d6
    jmp [RasterPart::LAST,a2]
.endproc

;; Goes to the next line of the plane, after a line of more than one word.
.proc EndLine
    swap d6
    move.w [Blit::INNER_WORDS - BLOCK,a6],d5
    ; Falls into EndWordLine.
.endproc

;; Goes to the next line of the plane, or returns after the last.
.proc EndWordLine
    swap d5
    subq.w #1,d5
    beq Done
    swap d5
    adda.w [Blit::SOURCE_WRAP - BLOCK,a6],a0
    adda.w [Blit::TARGET_WRAP - BLOCK,a6],a1
    jmp [a4]
    Done:
    rts
.endproc

;; Has a line's first word written, for an operation without a source.
.proc FillFirst
    jmp [RasterPart::FIRST,a2]
.endproc

;; Has a line's next word written, for an operation without a source.
.proc FillWord
    adda.w d3,a1
    jmp [a2]
.endproc

;; Goes on in a line, for an operation without a source.
.proc FillNext
    dbf d5,FillWord
    adda.w d3,a1
    swap d6
    jmp [RasterPart::LAST,a2]
.endproc

;; Goes to the next line of the plane, for an operation without a source.
.proc EndFillLine
    swap d6
    move.w [Blit::INNER_WORDS - BLOCK,a6],d5
    ; Falls into EndFillWordLine.
.endproc

;; Goes to the next line of the plane, or returns after the last, for an operation without a source and lines of one
;; word.
.proc EndFillWordLine
    swap d5
    subq.w #1,d5
    beq EndWordLine::Done
    swap d5
    adda.w [Blit::TARGET_WRAP - BLOCK,a6],a1
    jmp [a4]
.endproc

;; <Raster::CLEAR>, and what every operation without a routine comes out as, but <Raster::KEEP>. This routine and the
;; next ones each have their <RasterPart>s at the same distances from Whole, with bytes between them that nothing runs.
.proc RasterClear
    and.w d7,d0
    Whole:
    move.w #0,[a1]
    jmp [a3]
    ; The first word.
    and.w d7,d0
    not.w d6
    and.w d6,[a1]
    not.w d6
    jmp [a3]
    ; Not used.
    .dbyt 0, 0
    ; The last word.
    and.w d7,d0
    not.w d6
    and.w d6,[a1]
    not.w d6
    bra EndFillLine
.endproc

;; <Raster::REPLACE>.
.proc RasterReplace
    and.w d7,d0
    Whole:
    move.w d0,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0
    ; The first word.
    and.w d7,d0
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    jmp [a3]
    ; The last word.
    and.w d7,d0
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    bra.w EndLine
.endproc

;; <Raster::ERASE>.
.proc RasterErase
    and.w d7,d0
    Whole:
    not.w d0
    and.w d0,[a1]
    jmp [a3]
    ; The first word.
    and.w d7,d0
    and.w d6,d0
    not.w d0
    and.w d0,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0, 0
    ; The last word.
    and.w d7,d0
    and.w d6,d0
    not.w d0
    and.w d0,[a1]
    bra.w EndLine
.endproc

;; <Raster::PAINT>.
.proc RasterPaint
    and.w d7,d0
    Whole:
    or.w d0,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0
    ; The first word.
    and.w d7,d0
    and.w d6,d0
    or.w d0,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0, 0, 0
    ; The last word.
    and.w d7,d0
    and.w d6,d0
    or.w d0,[a1]
    bra.w EndLine
.endproc

;; <Raster::INVERSE>.
.proc RasterInverse
    and.w d7,d0
    Whole:
    not.w d0
    move.w d0,[a1]
    jmp [a3]
    ; The first word.
    and.w d7,d0
    or.w d6,[a1]
    and.w d6,d0
    eor.w d0,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0, 0
    ; The last word.
    and.w d7,d0
    or.w d6,[a1]
    and.w d6,d0
    eor.w d0,[a1]
    bra.w EndLine
.endproc

;; <Raster::SET>.
.proc RasterSet
    and.w d7,d0
    Whole:
    move.w #$FFFF,[a1]
    jmp [a3]
    ; The first word.
    and.w d7,d0
    or.w d6,[a1]
    jmp [a3]
    ; Not used.
    .dbyt 0, 0, 0, 0
    ; The last word.
    and.w d7,d0
    or.w d6,[a1]
    bra.w EndFillLine
.endproc
