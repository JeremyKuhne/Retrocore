; retrocore: style=strict
;; TOS: COPYING A RECTANGLE OF PIXELS WITHOUT THE BLITTER
;;
;; What Tos.Copy.asm has the blitter do, with the processor. The way through a line is put together from four pieces,
;; which go on from one to the next by address registers: A4 has the routine that gets the source for a line's first
;; word, A2 the rule that writes (<LogicRoutine>), and A3 what comes after the first word, which goes on to the middle
;; words and the last one and then to <EndLine>. Tos.asm describes the system as a whole.

;; Copies a rectangle of pixels, one plane after the other. When the target has the higher address, it goes from the end
;; to the start, so that the two may overlap.
;; In: a6 = <CopyJob>, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
.proc CopyWithoutBlitter
    ; D1 and D2: how far the pixels move to the left. D4: the source's words less 1, and then how far to turn them. D5:
    ; the number of the entry in <WordTakers>. D6: the target's words less 1.
    moveq #15,d5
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

    ; A copy of three words a line or more that changes nothing and moves nothing has a faster way.
    bne GetWay
    tst.l [CopyJob::FRONT_COLOR,a6]
    bne GetWay
    cmpi.b #LogicRules::COPY,[CopyJob::RULES,a6]
    bne GetWay
    move.w d4,d7
    add.w d6,d7
    cmp.w #4,d7
    bcs GetWay
    tst.l [CopyJob::PATTERN,a6]
    beq.w CopyWords

    ; The entry: 1 for pixels that move to the right, 2 when they move by 8 or more, which is done by turning them the
    ; other way, 4 for the way from the end, and 8 when the source and the target have different numbers of words.
    GetWay:
    move.w d6,d0
    subq.w #1,d0
    move.w d0,[CopyJob::MIDDLE_WORDS,a6]
    and.w #1,d5
    lsl.w #3,d5
    move.w d4,d7
    move.w d1,d4
    move.w d1,d2
    tst.w d4
    bgt TestFar
    beq GetPlaces
    neg.w d4
    addq.w #1,d5
    TestFar:
    cmp.w #8,d4
    blt GetPlaces
    addq.w #2,d5
    neg.w d4
    add.w #16,d4
    GetPlaces:
    move.w [CopyJob::SOURCE_LEFT,a6],d0
    move.w [CopyJob::SOURCE_TOP,a6],d1
    bsr.w GetSourcePlace
    muls [CopyJob::SOURCE_STEP,a6],d7
    sub.w d3,d7
    move.w [CopyJob::TARGET_LEFT,a6],d0
    move.w [CopyJob::TARGET_TOP,a6],d1
    move.w d1,[CopyJob::PATTERN_PLACE,a6]
    bsr.w GetTargetPlace
    muls [CopyJob::TARGET_STEP,a6],d6
    sub.w d3,d6
    cmpa.l a1,a0
    bhi GoForward
    bne GoBack
    tst.w d2
    bge GoForward
    GoBack:
    addq.w #4,d5
    move.w [CopyJob::SOURCE_RIGHT,a6],d0
    move.w [CopyJob::SOURCE_BOTTOM,a6],d1
    bsr.w GetSourcePlace
    move.w [CopyJob::TARGET_RIGHT,a6],d0
    move.w [CopyJob::TARGET_BOTTOM,a6],d1
    move.w d1,[CopyJob::PATTERN_PLACE,a6]
    bsr.w GetTargetPlace
    neg.w [CopyJob::PATTERN_LINE,a6]
    bra SetSkips
    GoForward:
    neg.w d7
    neg.w d6
    SetSkips:
    move.w d7,[CopyJob::SOURCE_SKIP,a6]
    move.w d6,[CopyJob::TARGET_SKIP,a6]
    bsr.w GetMasks
    move.w [CopyJob::SOURCE_STEP,a6],d2
    move.w [CopyJob::TARGET_STEP,a6],d3
    btst #2,d5
    beq SetPlaces
    swap d6
    neg.w d2
    neg.w d3
    SetPlaces:
    move.l a0,[CopyJob::SOURCE_PLACE,a6]
    move.l a1,[CopyJob::TARGET_PLACE,a6]
    asl.w #3,d5
    movea.l [WordTakers + 4,pc,d5.w],a3
    movea.l [WordTakers,pc,d5.w],a4

    ; One word a line at the target: both masks in one. When the source has one word too, it can be turned by itself.
    tst.w [CopyJob::MIDDLE_WORDS,a6]
    bge.w CopyPlanesPlain
    move.l d6,d0
    swap d0
    and.w d0,d6
    lea [EndLine],a3
    btst #6,d5
    bne.w CopyPlanesPlain
    lsr.w #1,d5
    and.w #$C,d5
    movea.l [OneWordTakers,pc,d5.w],a4
    bra.w CopyPlanesPlain
.endproc

;; The routines for one word that becomes one word, by the lowest two bits of the entry's number: to the left, to the
;; right, and the same exchanged for 8 pixels or more.
OneWordTakers:
    Long TakeWordRol
    Long TakeWordRor
    Long TakeWordRor
    Long TakeWordRol

;; For each way through a line, the routine for the first word and the one that follows.
WordTakers:
    Long TakeFirstRol
    Long GoOnReadRol
    Long TakeFirstRor::TakeOne
    Long GoOnRor
    Long TakeFirstRor
    Long GoOnReadRor
    Long TakeFirstRol::TakeOne
    Long GoOnRol
    Long TakeFirstBackRol::TakeOne
    Long GoOnBackRol
    Long TakeFirstBackRor
    Long GoOnReadBackRor
    Long TakeFirstBackRor::TakeOne
    Long GoOnBackRor
    Long TakeFirstBackRol
    Long GoOnReadBackRol
    Long TakeFirstRol
    Long GoOnRol
    Long TakeFirstRor::TakeOne
    Long GoOnReadRor
    Long TakeFirstRor
    Long GoOnRor
    Long TakeFirstRol::TakeOne
    Long GoOnReadRol
    Long TakeFirstBackRol
    Long GoOnBackRol
    Long TakeFirstBackRor::TakeOne
    Long GoOnReadBackRor
    Long TakeFirstBackRor
    Long GoOnBackRor
    Long TakeFirstBackRol::TakeOne
    Long GoOnReadBackRol

;; Copies each plane.
;; In: a0, a1 = the first words of the source and the target; a3, a4 = the entry of <WordTakers>; a6 = <CopyJob>; d2 =
;;   the bytes from a word of the source to the next; d3 = the same for the target; d4 = how far to turn the source; d6
;;   = the mask for the first word, and in the high word the last
;; Uses: d0, d1, d5, d7, a0-a2, a4, a5
.proc CopyPlanesPlain
    ; With a pattern, <TakePattern> comes before the source.
    tst.l [CopyJob::PATTERN,a6]
    beq NextPlane
    lea [TakePattern],a5
    exg a5,a4
    move.w [CopyJob::PATTERN_LINE,a6],d0
    bge SetPlace
    neg.w d0
    SetPlace:
    muls [CopyJob::PATTERN_PLACE,a6],d0
    move.w d0,[CopyJob::PATTERN_PLACE,a6]

    ; The rule for the plane's bits of the two colors.
    NextPlane:
    clr.w d0
    lsr [CopyJob::FRONT_COLOR,a6]
    addx.w d0,d0
    lsr [CopyJob::BACK_COLOR,a6]
    addx.w d0,d0
    move.b [CopyJob::RULES,a6,d0.w],d0
    move.w d0,d1
    lsl.w #2,d1
    movea.l [LogicRoutines,pc,d1.w],a2
    move.w [CopyJob::HEIGHT,a6],d5
    swap d5
    move.w [CopyJob::MIDDLE_WORDS,a6],d5

    ; Four rules don't look at the source, nor at its pattern.
    move.w #1 << LogicRules::CLEAR | 1 << LogicRules::KEEP | 1 << LogicRules::INVERT | 1 << LogicRules::SET,d1
    btst d0,d1
    bne.w WritePlane
    tst.l [CopyJob::PATTERN,a6]
    beq CopyPlane
    lea [LogicRoutine::PATTERNED,a2],a2
    move.w [CopyJob::PATTERN_PLACE,a6],d7
    swap d7
    CopyPlane:
    jsr [a4]
    StepPlane:
    subq.w #1,[CopyJob::PLANES,a6]
    beq Return
    movea.l [CopyJob::SOURCE_PLACE,a6],a0
    adda.w [CopyJob::SOURCE_PLANE,a6],a0
    move.l a0,[CopyJob::SOURCE_PLACE,a6]
    movea.l [CopyJob::TARGET_PLACE,a6],a1
    adda.w [CopyJob::TARGET_PLANE,a6],a1
    move.l a1,[CopyJob::TARGET_PLACE,a6]
    move.l [CopyJob::PATTERN,a6],d0
    beq NextPlane
    movea.l d0,a2
    adda.w [CopyJob::PATTERN_PLANE,a6],a2
    move.l a2,[CopyJob::PATTERN,a6]
    bra NextPlane
    Return:
    rts
.endproc

;; The routines of the rules (<LogicRules>), at their entries for a whole word. The one for <LogicRules::KEEP> isn't
;; there, and its address isn't used.
LogicRoutines:
    Long Logic0::Whole
    Long Logic1::Whole
    Long Logic2::Whole
    Long Logic3::Whole
    Long Logic4::Whole
    Long Logic6
    Long Logic6::Whole
    Long Logic7::Whole
    Long Logic8::Whole
    Long Logic9::Whole
    Long Logic10::Whole
    Long Logic11::Whole
    Long Logic12::Whole
    Long Logic13::Whole
    Long Logic14::Whole
    Long Logic15::Whole

;; A plane for <CopyPlanesPlain> whose rule doesn't look at the source: the lines are written without reading it.
;; In: a1 = the target's first word; a2 = the rule's routine; d0 = the rule; d3 = the bytes to the target's next word;
;;   d6 = the masks; d5 = the lines, in the high word, and the middle words of a line, or -1; a6 = <CopyJob>
.proc WritePlane
    cmp.w #LogicRules::KEEP,d0
    beq CopyPlanesPlain::StepPlane
    movem.l a3-a4,-[a7]
    lea [WriteFirst],a4
    lea [GoOnWriting],a3
    tst.w d5
    bge Write
    lea [EndWrittenLine],a3
    Write:
    jsr [a4]
    movem.l [a7]+,a3-a4
    bra.w CopyPlanesPlain::StepPlane
.endproc

;; Gets the masks for a line's ends.
;; In: a6 = <CopyJob>
;; Out: d6 = the bits to write of the first word, and in the high word those of the last
;; Uses: d0
.proc GetMasks
    move.w [CopyJob::TARGET_RIGHT,a6],d0
    and.w #LAST_PIXEL,d0
    add.w d0,d0
    move.w [PlainFirstPixels + 2,pc,d0.w],d6
    swap d6
    move.w [CopyJob::TARGET_LEFT,a6],d0
    and.w #LAST_PIXEL,d0
    add.w d0,d0
    move.w [PlainFirstPixels,pc,d0.w],d6
    not.w d6
    rts
.endproc

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
PlainFirstPixels:
    .dbyt 0, $8000, $C000, $E000, $F000, $F800, $FC00, $FE00
    .dbyt $FF00, $FF80, $FFC0, $FFE0, $FFF0, $FFF8, $FFFC, $FFFE
    .dbyt $FFFF

;; Gets the address of a source's word.
;; In: a6 = <CopyJob>; d0 = the column; d1 = the line
;; Out: a0 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
.proc GetSourcePlace
    movea.l [CopyJob::SOURCE,a6],a0
    move.w [CopyJob::SOURCE_BYTES,a6],d3
    lsr.w #4,d0
    muls [CopyJob::SOURCE_STEP,a6],d0
    muls d3,d1
    add.l d0,d1
    adda.l d1,a0
    rts
.endproc

;; Gets the address of a target's word.
;; In: a6 = <CopyJob>; d0 = the column; d1 = the line
;; Out: a1 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
.proc GetTargetPlace
    movea.l [CopyJob::TARGET,a6],a1
    move.w [CopyJob::TARGET_BYTES,a6],d3
    lsr.w #4,d0
    muls [CopyJob::TARGET_STEP,a6],d0
    muls d3,d1
    add.l d0,d1
    adda.l d1,a1
    rts
.endproc

;; <CopyWithoutBlitter> for pixels that stay in their places in the words and aren't changed.
;; In: a6 = <CopyJob>; d4, d6 = the words of a line less 1, at least 2
;; Uses: d0-d7, a0, a1, a4, a5
.proc CopyWords
    ; A4 and A5: the way from a line's end to the next line. D2 and D3: that from a word to the next. D4: the planes.
    ; D5: the middle words less 1. D7: the lines.
    move.w d4,d0
    subq.w #2,d0
    move.w d0,[CopyJob::MIDDLE_WORDS,a6]
    move.w [CopyJob::SOURCE_STEP,a6],d5
    muls d5,d4
    move.w [CopyJob::TARGET_STEP,a6],d7
    muls d7,d6
    move.w [CopyJob::SOURCE_LEFT,a6],d0
    move.w [CopyJob::SOURCE_TOP,a6],d1
    bsr GetSourcePlace
    sub.w d3,d4
    move.w [CopyJob::TARGET_LEFT,a6],d0
    move.w [CopyJob::TARGET_TOP,a6],d1
    bsr GetTargetPlace
    sub.w d3,d6
    cmpa.l a1,a0
    bcc GoForward
    move.w [CopyJob::SOURCE_RIGHT,a6],d0
    move.w [CopyJob::SOURCE_BOTTOM,a6],d1
    bsr GetSourcePlace
    move.w [CopyJob::TARGET_RIGHT,a6],d0
    move.w [CopyJob::TARGET_BOTTOM,a6],d1
    bsr GetTargetPlace
    neg.w d5
    neg.w d7
    bra GetEnds
    GoForward:
    neg.w d4
    neg.w d6
    GetEnds:
    move.w d5,d2
    move.w d7,d3
    movea.w d4,a4
    movea.w d6,a5
    bsr.w GetMasks
    tst.w d2
    bpl SetPlaces
    swap d6
    SetPlaces:
    move.l a0,[CopyJob::SOURCE_PLACE,a6]
    move.l a1,[CopyJob::TARGET_PLACE,a6]
    move.w [CopyJob::HEIGHT,a6],d7
    move.w [CopyJob::PLANES,a6],d4
    bra CountPlane

    ; A mask chooses between the source's bits and the target's: the difference of the two, masked, changes one into the
    ; other.
    NextLine:
    move.w [a0],d0
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    adda.w d2,a0
    adda.w d3,a1
    NextWord:
    move.w [a0],[a1]
    adda.w d2,a0
    adda.w d3,a1
    dbf d5,NextWord
    swap d6
    move.w [a0],d0
    move.w [a1],d1
    eor.w d1,d0
    and.w d6,d0
    eor.w d1,d0
    move.w d0,[a1]
    swap d6
    adda.w a4,a0
    adda.w a5,a1
    CountLine:
    move.w [CopyJob::MIDDLE_WORDS,a6],d5
    dbf d7,NextLine
    move.w [CopyJob::HEIGHT,a6],d7
    movea.l [CopyJob::SOURCE_PLACE,a6],a0
    movea.l [CopyJob::TARGET_PLACE,a6],a1
    adda.w [CopyJob::SOURCE_PLANE,a6],a0
    adda.w [CopyJob::TARGET_PLANE,a6],a1
    move.l a0,[CopyJob::SOURCE_PLACE,a6]
    move.l a1,[CopyJob::TARGET_PLACE,a6]
    CountPlane:
    dbf d4,CountLine
    rts
    .if TOS_VERSION != $102
    nop
    ; Nothing comes here.
    .endif
.endproc
