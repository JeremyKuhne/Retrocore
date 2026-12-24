; retrocore: style=strict
;; Macintosh SE ROM: TextEdit, the drawing of a text's lines ($410C3E-$411351)
;;
;; <DoText> draws, inverts or finds the characters between two places. It takes a line at a time, and in a line the runs
;; of a styled text.

;; Finds the character at a distance from a text's start. <FindCharacterVector> does it.
;; In: a0 = the text, d0 = how many characters, d1 = the distance, words
;; Out: d0 = the width up to the character, a word, with 1 in the high word, or 0 there and the whole width if the text
;;   ends before, d1 = the number of characters up to this one, with it, a word, d2 = 1 if the distance is in its left
;;   half, and else 0
;; Keeps: d3-d7, a2-a6
.proc FindCharacter
    move.l [FindCharacterVector].w,-[a7]
    rts
.endproc

;; What <FindCharacterVector> holds.
;; In: a0 = the text, d0 = how many characters, d1 = the distance, words
;; Out: d0-d2 = as <FindCharacter> gives them
;; Keeps: d3-d7, a2-a6
.proc FindCharacterRoutine
    movem.l d3-d4/a4,-[a7]
    move.w d1,d3
    moveq #0,d4
    move.w d0,d4

    ; The widths go to a table, a word for each character and one more: on the stack, if <TABLE_STACK_ROOM> bytes are
    ; free besides, or otherwise in a block. D1 is the bytes on the stack. The block's size is a mistake: what would be
    ; left of the stack, and not the table's. A table that is larger than the room goes on the stack all the same.
    addq.w #1,d0
    ext.l d0
    add.l d0,d0
    move.l d0,d1
    Trap StackSpace
    sub.l d1,d0
    cmpi.l #TABLE_STACK_ROOM,d0
    bcs FromHeap
    suba.l d1,a7
    movea.l a7,a4
    bra HasRoom
    FromHeap:
    move.l a0,-[a7]
    Trap NewPtr
    movea.l a0,a4
    movea.l [a7]+,a0
    moveq #0,d1
    tst.w d0
    beq HasRoom
    Trap SysError
    HasRoom:
    move.l d1,-[a7]
    move.w d4,-[a7]
    move.l a0,-[a7]
    move.l a4,-[a7]
    Trap MeasureText
    move.w d4,d1
    add.l d4,d4
    adda.l d4,a4

    ; From the end back to the last width that isn't larger than the distance.
    cmp.w [a4],d3
    bgt AllFit
    NextBack:
    cmp.w -[a4],d3
    bge Found
    subq.w #1,d1
    bne NextBack
    addq.w #1,d1

    ; The character's middle.
    Found:
    move.w [2,a4],d2
    move.w [a4],d4
    sub.w d4,d2
    asr.w #1,d2
    add.w d2,d4
    moveq #1,d0
    swap d0
    moveq #0,d2
    cmp.w d4,d3
    bge HasAnswer
    moveq #1,d2
    bra HasAnswer
    AllFit:
    moveq #0,d0
    moveq #0,d2
    HasAnswer:
    move.w [a4],d0
    move.l [a7]+,d3 ; the bytes on the stack
    beq FreeTable
    adda.l d3,a7
    bra Done

    ; A4 is at the width that was found, and not at the block's start: a mistake, unless that is the first one.
    FreeTable:
    movem.l d0-d2,-[a7]
    movea.l a4,a0
    Trap DisposPtr
    movem.l [a7]+,d0-d2
    Done:
    movem.l [a7]+,d3-d4/a4
    rts
.endproc

;; Finds the place in a line that the mouse is at: <DoText> with <TextAction::FIND>.
;; In: d3 = the place where the line starts, d4 = the place where it ends, words, a3 = the <TextRecord>, a6 =
;;   <DoTextFrame>'s frame
.proc FindInLine
    bsr.w FindFirstLine
    move.w [a2],d3
    move.w d3,d4
    bsr.w FindLineBox

    ; D5 is how far the mouse is from the start of the line, and of each run then, D3 the line's start, and D6 its end.
    move.w [a2],d7
    move.w [TextRecord::MOUSE + Point::ACROSS,a3],d5
    sub.w [TextRecord::SELECTION + Rectangle::LEFT,a3],d5
    move.w [TextRecord::SELECTION + Rectangle::LEFT,a3],[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    move.w #FAR_LEFT,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.w [2,a2],d6
    tst.w [TextRecord::SIZE,a3]
    bmi HasStyles
    moveq #1,d2
    move.w d3,d1
    move.w d6,d0
    bra EndKnown
    HasStyles:
    move.w d3,d0
    move.w d6,d1
    bsr.w FindRuns
    movea.l a0,a2
    move.w d0,d2
    movea.l [StyledText::STYLES,a3],a0
    Trap HLock
    movea.l a2,a0
    NextRun:
    movea.l a0,a2
    bsr.w UseRunStyle
    move.w [a0],d1
    addq.l #StyleRun::BYTES,a0
    move.w [a0],d0
    cmp.w d3,d1
    bcc StartKnown
    move.w d3,d1
    StartKnown:
    move.w d1,d7
    cmp.w d0,d6
    bcc EndKnown
    move.w d6,d0
    EndKnown:

    ; D1 and D0 are the part of the run that is in the line. D4 says where the line's parts are through.
    move.w d2,-[a7]
    sub.w d1,d0
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    adda.w d1,a0
    move.w d5,d1
    moveq #0,d2
    bsr.w FindCharacter
    add.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    sub.w d0,d5
    add.w d1,d7
    swap d0
    tst.w d0
    bne Found
    add.w d1,d4
    cmp.w d4,d6
    bls AfterEnd
    movea.l a2,a0
    move.w [a7]+,d2
    bsr.w GoToNextRun
    subq.w #1,d2
    bne NextRun
    moveq #1,d7
    bra Before

    ; At the end of a line, a return stays after the place.
    AfterEnd:
    move.w #FAR_RIGHT,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    moveq #0,d2
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[-1,a0,d7.w]
    bne Found
    moveq #1,d2

    ; In the left half of the character, the place is before it.
    Found:
    addq.l #2,a7
    sf [TextRecord::CLICK_KIND,a3]
    tst.w d2
    beq PlaceKnown
    Before:
    subq.w #1,d7
    st [TextRecord::CLICK_KIND,a3]
    PlaceKnown:
    tst.w [TextRecord::SIZE,a3]
    bpl Give
    movea.l [StyledText::STYLES,a3],a0
    Trap HUnlock
    Give:
    move.w d7,d0
    bra.w DrawLines::EndDoText
.endproc

;; Draws characters: <DoText> with <TextAction::DRAW>.
.proc DrawLines
    bsr.w LimitToView
    bsr.w FindFirstLine
    bsr.w FindLineBox
    NextLine:
    bsr.w FindPart
    bls.w EndDoText
    bsr.w StretchPart
    tst.w [MenuTextSide].w
    beq PartKnown
    move.w #FAR_LEFT,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    PartKnown:
    move.w d4,d6
    bsr.w ErasePart
    move.w [DoTextFrame::PART_LEFT,a6],-[a7]
    move.w [TextRecord::SELECTION,a3],-[a7]

    ; The pen goes to the part's left, on the base line.
    move.w [TextRecord::ASCENT,a3],d0
    tst.w [TextRecord::SIZE,a3]
    bmi HasStyles
    add.w d0,[a7]
    Trap MoveTo
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    adda.l d3,a0
    move.l a0,-[a7]
    clr.w -[a7]
    move.w d4,-[a7]
    sub.w d3,[a7]
    Trap DrawText
    bra.w LineDone
    HasStyles:
    tst.w d0
    bpl HasAscent
    bsr.w GetLineNumber
    ext.l d0
    lsl.l #2,d0 ; times <LineSize::BYTES>
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::LINES,a0],a0
    movea.l [a0],a0
    move.w [LineSize::ASCENT,a0,d0.l],d0
    HasAscent:
    add.w d0,[a7]
    Trap MoveTo

    ; Each run in its style, as far as it is in the part.
    move.w d3,d0
    move.w d4,d1
    bsr.w FindRuns
    move.w d0,d2
    NextRun:
    movea.l a0,a4
    bsr.w UseRunStyle
    move.w [a0],d0
    addq.w #StyleRun::BYTES,a0
    move.w d6,d4
    cmp.w [a0],d6
    bcs EndKnown
    move.w [a0],d4
    EndKnown:
    move.w d2,-[a7]
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmp.w d3,d0
    bcc StartKnown
    move.w d3,d0
    StartKnown:
    adda.w d0,a0
    move.l a0,-[a7]
    clr.w -[a7]
    move.w d4,-[a7]
    sub.w d0,[a7]
    Trap DrawText
    movea.l a4,a0
    move.w [a7]+,d2
    bsr.w GoToNextRun
    subq.w #1,d2
    bne NextRun
    LineDone:
    bsr.w GetLineNumber
    addq.w #1,d0
    bsr.w GoToNextLine
    move.w [a2],d3
    bra.w NextLine

    ;; Ends <DoText>.
    ;; Out: a0 = the port in use
    EndDoText:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a5],a0
    movea.l [a0],a0
    rts
.endproc

;; Erases a part of a line, but not its first character, unless that is the line's first one.
;; In: d3 = the first character's place, a word, a2 = the line's entry in <TextRecord::LINE_STARTS>, a3 = the
;;   <TextRecord>, with the rectangle in <TextRecord::SELECTION>
;; Out: d0-d2 = changed, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc ErasePart
    move.w [TextRecord::SELECTION + Rectangle::LEFT,a3],-[a7]
    cmp.w [a2],d3
    beq Erase
    tst.w [TextRecord::SIZE,a3]
    bpl HasStyle
    move.w d3,d0
    move.w d0,d1
    bsr.w FindRuns
    bsr.w UseRunStyle
    HasStyle:
    subq.l #2,a7
    movea.l [TextRecord::TEXT,a3],a0
    move.l [a0],-[a7]
    move.w d3,-[a7]
    move.w #1,-[a7]
    Trap TextWidth
    move.w [a7]+,d0
    add.w d0,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    Erase:
    pea [TextRecord::SELECTION,a3]
    Trap EraseRect
    move.w [a7]+,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    rts
.endproc

;; Finds the runs of a part of a styled text.
;; In: d0 = the part's start, d1 = its end, words, a3 = the <TextRecord>
;; Out: d0 = how many runs it is in, a word, a0 = the first one's <StyleRun>, or, if <MenuTextSide> has text start at
;;   the right, the last one's, d1 = changed, a1 = changed
;; Keeps: d2-d7, a2-a7
.proc FindRuns
    bsr.w FindRun
    bsr.w CountRuns
    tst.w [MenuTextSide].w
    beq Done
    moveq #0,d1
    move.w d0,d1
    subq.w #1,d1
    lsl.l #2,d1 ; times <StyleRun::BYTES>
    adda.l d1,a0
    Done:
    rts
.endproc

;; Goes to the next run in the order in which they are drawn, from the left.
;; In: a0 = a <StyleRun>
;; Out: a0 = the next one, or, if <MenuTextSide> has text start at the right, the one before it
;; Keeps: d0-d7, a1-a7
.proc GoToNextRun
    tst.w [MenuTextSide].w
    beq FromLeft
    subq.l #StyleRun::BYTES,a0
    bra Done
    FromLeft:
    addq.l #StyleRun::BYTES,a0
    Done:
    rts
.endproc

;; Finds the rectangle of the characters that are in one line, for <TextRecord::SELECTION>, and moves the pen there.
;; In: d3 = the first one's place, d5 = the place after the last one, words, a2 = the line's entry in
;;   <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, with the line's top, bottom and start in <TextRecord::SELECTION>,
;;   a6 = <DoTextFrame>'s frame
;; Out: d4 = the place where the line's part ends, d0-d1 = changed, d7 = changed, carry or zero = set if there are none
.proc FindPart
    move.w d5,d4
    cmp.w [2,a2],d4
    bcs EndKnown
    move.w [2,a2],d4
    EndKnown:
    bsr.w FindPartBox
    cmp.w d3,d5
    rts
.endproc

;; Saves the registers for <DrawLines::EndDoText>, and finds the line that a place is in.
;; In: d3-d4 = the two places, in any order, words, a3 = the <TextRecord>
;; Out: d3 = the first place, d4 = the last one, longs, d5 = the last one, a word, a2 = the line's entry in
;;   <TextRecord::LINE_STARTS>
.proc FindFirstLine
    movea.l [a7]+,a0
    movem.l d2-d7/a2-a4,-[a7]
    move.l a0,-[a7]
    cmp.w d3,d4
    bcc InOrder
    exg d4,d3
    InOrder:
    cmp.w [TextRecord::LENGTH,a3],d4
    bcs EndKnown
    move.w [TextRecord::LENGTH,a3],d4
    EndKnown:
    lea [TextRecord::LINE_STARTS,a3],a2
    and.l [IsWordEnd + 2,pc],d4
    move.w d4,d5
    and.l [IsWordEnd + 2,pc],d3
    beq Done
    move.w d3,d0
    bsr.w SkipLines
    Done:
    rts
.endproc

;; Goes on to the line that a place is in. The place where a line ends is taken as the start of the next one.
;; In: d0 = the place, a word, a2 = the entry of a line before it, or of its own, in <TextRecord::LINE_STARTS>
;; Out: a2 = the line's entry
;; Keeps: d0-d7, a0-a1, a3-a7
.proc SkipLines
    cmp.w [2,a2],d0
    bls LineFound
    addq.w #2,a2
    bra SkipLines

    ; The place where a line ends is taken as the start of the next one.
    LineFound:
    bne Done
    addq.w #2,a2
    Done:
    rts
.endproc

;; Draws, inverts or finds something in a text.
;; In: d7 = one of <TextAction>, a word, d3 = the first place, d4 = the last place, words, a3 = the <TextRecord>
;; Out: a0 = the port in use, d0 = the place, for <TextAction::FIND>, d3-d4 = no further than what is seen, for
;;   <TextAction::DRAW> and <TextAction::INVERT>
;; Keeps: d2, d5-d7, a2-a7
.proc DoText
    move.l [TEDoText].w,-[a7]
    rts

    ;; What <TEDoText> holds.
    Standard:
    link a6,#DoTextFrame::LOCALS
    tst.w d7
    beq.w FindInLine
    bgt Invert
    cmpi.w #TextAction::DRAW,d7
    beq.w DrawLines

    ; The caret. A place where one line ends and the next starts is on the next one only if <TextRecord::CLICK_KIND>
    ; says so, or at the end of the text only after a return.
    bsr FindFirstLine
    tst.w d3
    beq LineKnown
    cmp.w [a2],d3
    bne LineKnown
    move.w [TextRecord::LENGTH,a3],d0
    beq LineKnown
    cmp.w d0,d3
    bcs InText
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[-1,a0,d3.w]
    beq LineKnown
    bra AtEnd
    InText:
    tst.b [TextRecord::CLICK_KIND + 1,a3]
    bne LineKnown
    AtEnd:
    subq.w #2,a2
    LineKnown:
    bsr.w FindLineBox
    bsr.w FindPart

    ; It is a pixel wide, left of the character.
    move.w [DoTextFrame::PART_LEFT,a6],d0
    move.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    subq.w #1,d0
    move.w d0,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    bra.w DrawLines::EndDoText

    ; The part in the first line.
    Invert:
    bsr.w LimitToView
    bsr.w FindFirstLine
    bsr.w FindLineBox
    bsr.w FindPart
    bls Done
    bsr.w StretchPart
    move.l [TextRecord::HILITE_HOOK,a3],d0
    bsr.w InvertPart

    ; The selection goes on: all lines up to the last one are one rectangle.
    cmp.w [2,a2],d5
    bls Done
    bsr.w GetLineNumber
    move.w d0,d1
    move.w d5,d0
    bsr.w SkipLines
    bsr.w GetLineNumber
    addq.w #1,d1
    cmp.w d0,d1
    beq LastLine
    move.w d0,-[a7]
    exg d0,d1
    move.w [TextRecord::SELECTION + Rectangle::BOTTOM,a3],[TextRecord::SELECTION,a3]
    bsr.w GetHeightOfLines
    add.w d0,[TextRecord::SELECTION + Rectangle::BOTTOM,a3]
    move.w #FAR_LEFT,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.w #FAR_RIGHT,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    move.l [TextRecord::HILITE_HOOK,a3],d0
    bsr.w InvertPart
    move.w [a7]+,d0

    ; And the part in the last line.
    LastLine:
    bsr.w GoToNextLine
    move.w [a2],d3
    bsr.w FindPart
    bls Done
    bsr.w StretchPart
    move.l [TextRecord::HILITE_HOOK,a3],d0
    bsr.w InvertPart
    Done:
    bra.w DrawLines::EndDoText
.endproc

;; Makes the rectangle of a line's part go to the left end of the view, if it has the line's leftmost character, and to
;; the right end, if it has the rightmost one.
;; In: d3 = the part's start, d4 = its end, words, a2 = the line's entry in <TextRecord::LINE_STARTS>, a3 = the
;;   <TextRecord>, with the rectangle in <TextRecord::SELECTION>
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc StretchPart
    move.w [a2],d0
    move.w [2,a2],d1
    tst.w [TextRecord::SIZE,a3]
    bpl HasEnds
    tst.w [MenuTextSide].w
    beq HasEnds

    ; With text that starts at the right, the line's last run is the leftmost one, and its first run the rightmost one.
    bsr.w FindRuns
    subq.w #1,d0
    bne HasRuns
    move.w [a2],d0
    move.w [2,a2],d1
    bra HasEnds
    HasRuns:
    subq.w #1,d0
    lsl.w #2,d0 ; times <StyleRun::BYTES>
    neg.w d0
    move.w [0,a0,d0.w],d1 ; where the second run starts
    move.w [a2],d0
    cmp.w [a0],d0
    bcc HasEnds
    move.w [a0],d0
    HasEnds:
    cmp.w d0,d3
    bne CheckRight
    move.w #FAR_LEFT,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    CheckRight:
    cmp.w d1,d4
    bne Done
    move.w #FAR_RIGHT,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    Done:
    rts
.endproc

;; Goes on to the next line: finds where it starts, and its rectangle, right under the last one.
;; In: d0 = the line's number, a word, a3 = the <TextRecord>, with the last line's bottom in <TextRecord::SELECTION>, a6
;;   = <DoTextFrame>'s frame
;; Out: a2 = its entry in <TextRecord::LINE_STARTS>, TextRecord::SELECTION = the line's top and bottom, and its start as
;;   the left and the right, d0-d1 = changed, d6-d7 = changed, a0-a1 = changed
.proc GoToNextLine
    move.w [TextRecord::SELECTION + Rectangle::BOTTOM,a3],[TextRecord::SELECTION,a3]
    bsr.w GetHeightOfLine
    add.w d1,[TextRecord::SELECTION + Rectangle::BOTTOM,a3]
    add.w d0,d0
    lea [TextRecord::LINE_STARTS,a3,d0.w],a2
    move.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],[TextRecord::SELECTION + Rectangle::LEFT,a3]
    bsr.w FindLineBox::FindStart
    rts
.endproc

;; Gets the number of a line.
;; In: a2 = its entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>
;; Out: d0 = the number, from 0, a0 = the address of <TextRecord::LINE_STARTS>
;; Keeps: d1-d7, a1-a7
.proc GetLineNumber
    lea [TextRecord::LINE_STARTS,a3],a0
    move.l a2,d0
    sub.l a0,d0
    asr.l #1,d0
    rts
.endproc

;; Finds the rectangle of a line, and where it starts.
;; In: a2 = the line's entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a6 = <DoTextFrame>'s frame
;; Out: TextRecord::SELECTION = the line's top and bottom, and its start as the left and the right, DoTextFrame::START =
;;   the same start, d0-d1 = changed, d6-d7 = changed, a0-a1 = changed
.proc FindLineBox
    bsr GetLineNumber
    move.w d0,d1
    moveq #0,d0
    bsr.w GetHeightOfLines

    ; <TextRecord::DESTINATION> is copied to <TextRecord::SELECTION>.
    lea [TextRecord::VIEW,a3],a0
    lea [TextRecord::LINE_HEIGHT,a3],a1
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    add.w d0,[a1]
    move.w [a1],[4,a1]
    move.w d1,d0
    bsr.w GetHeightOfLine
    add.w d1,[4,a1]

    ; Finds where the line starts. Text that starts at the right goes there if nothing else is set.
    FindStart:
    move.w [TextRecord::JUSTIFICATION,a3],-[a7]
    bne HasPlace
    move.w [MenuTextSide].w,[a7]
    beq StartKnown
    HasPlace:
    bsr.w MeasureWholeLine

    ; What the line leaves free goes before it, or half of that.
    move.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],d1
    sub.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],d1
    sub.w d0,d1
    subq.w #1,d1
    tst.w [a7]
    bmi AllOfIt
    asr.w #1,d1
    AllOfIt:
    add.w d1,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    StartKnown:
    addq.w #1,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.w [TextRecord::SELECTION + Rectangle::LEFT,a3],[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    move.w [TextRecord::SELECTION + Rectangle::LEFT,a3],[DoTextFrame::START,a6]
    addq.l #2,a7
    rts
.endproc

;; Finds how high some lines are together. For a styled text, the lines' own heights count here even if
;; <TextRecord::LINE_HEIGHT> has one for all.
;; In: d0 = the first line's number, d1 = the number after the last one, words, a3 = the <TextRecord>
;; Out: d0 = the height, a word, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc GetHeightOfLines
    movem.l d1-d2,-[a7]
    sub.w d0,d1
    beq AllSame
    move.w [TextRecord::LINE_HEIGHT,a3],d2
    bmi HasSizes
    tst.w [TextRecord::SIZE,a3]
    bmi HasSizes
    AllSame:
    mulu d1,d2
    bra.w Done
    HasSizes:
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::LINES,a0],a0
    movea.l [a0],a0
    lsl.w #2,d0 ; times <LineSize::BYTES>
    adda.w d0,a0
    moveq #0,d2
    NextLine:
    move.w [a0],d0
    andi.w #LINE_HEIGHT_MASK,d0
    add.w d0,d2
    addq.w #LineSize::BYTES,a0
    subq.w #1,d1
    bne NextLine
    Done:
    move.l d2,d0
    movem.l [a7]+,d1-d2
    rts
.endproc

;; Gets a line's height: <TextRecord::LINE_HEIGHT>, or, if that is negative in a styled text, the line's own.
;; In: d0 = the line's number, a word, a3 = the <TextRecord>
;; Out: d1 = the height, a word, a0 = changed
;; Keeps: d0, d2-d7, a1-a7
.proc GetHeightOfLine
    move.w [TextRecord::LINE_HEIGHT,a3],d1
    bpl Done
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::LINES,a0],a0
    movea.l [a0],a0
    move.w d0,d1
    lsl.w #2,d1 ; times <LineSize::BYTES>
    move.w [0,a0,d1.w],d1
    andi.w #LINE_HEIGHT_MASK,d1
    Done:
    rts
.endproc

;; Finds how wide a line is, without the spaces at its end.
;; In: a2 = its entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>
;; Out: d0 = the width, a word, d6-d7 = changed
.proc MeasureWholeLine
    move.w [a2],d6
    move.w [2,a2],d7
.endproc

;; Finds how wide characters are, without the spaces and what else ends a word after the last one.
;; In: d6 = the first one's place, d7 = the place after the last one, words, a3 = the <TextRecord>
;; Out: d0 = the width, a word, d7 = changed
.proc MeasureLine
    move.l [MeasureLineVector].w,-[a7]
    rts

    ;; What <MeasureLineVector> holds.
    Standard:
    cmp.w [TextRecord::LENGTH,a3],d6
    beq.w None
    cmp.w d6,d7
    bls.w None
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    NextSpace:
    subq.w #1,d7
    cmp.w d6,d7
    beq EndKnown
    cmpi.b #' ',[0,a0,d7.w]
    bls NextSpace
    EndKnown:
    addq.w #1,d7

    ;; Finds how wide they are with the spaces.
    MeasureAll:
    cmp.w d6,d7
    bls.w None
    movem.l d2/d4/d6,-[a7]
    and.l [IsWordEnd + 2,pc],d6
    tst.w [TextRecord::SIZE,a3]
    bmi HasStyles
    move.w d7,d0
    bsr.w MeasurePart
    move.w d1,d0
    bra Done

    ; Adds up the runs, each in its style.
    HasStyles:
    moveq #0,d4
    move.w d6,d0
    bsr.w FindRun
    move.w d7,d1
    bsr.w CountRuns
    move.w d0,d2
    NextRun:
    bsr.w UseRunStyle
    addq.w #StyleRun::BYTES,a0
    move.w [a0],d0
    cmp.w d0,d7
    bcc RunEndKnown
    move.w d7,d0
    RunEndKnown:
    move.w d2,-[a7]
    bsr.w MeasurePart
    add.w d1,d4
    move.w [a7]+,d2
    move.w [a0],d6
    subq.w #1,d2
    bne NextRun
    move.w d4,d0
    Done:
    movem.l [a7]+,d2/d4/d6
    rts
    None:
    moveq #0,d0
    rts
.endproc

;; Finds how wide characters are in the port's font.
;; In: d6 = the first one's place, d0 = the place after the last one, words, a3 = the <TextRecord>
;; Out: d1 = the width, a word, d0 = changed, d2 = changed, a1 = changed
;; Keeps: d3-d7, a0, a2-a7
.proc MeasurePart
    move.l a0,-[a7]
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    move.w d6,d1
    sub.w d1,d0
    moveq #0,d2
    bsr.w MeasureCharacters
    movea.l [a7]+,a0
    rts
.endproc

;; Finds how wide a part of a text is. <TextWidthVector> does it.
;; In: a0 = the text, d1 = the first character's place, d0 = how many characters, words
;; Out: d1 = the width, a word
;; Keeps: d3-d7, a2-a6
.proc MeasureCharacters
    move.l [TextWidthVector].w,-[a7]
    rts
.endproc

;; What <TextWidthVector> holds.
;; In: a0 = the text, d1 = the first character's place, d0 = how many characters, words
;; Out: d1 = the width, a word
;; Keeps: d3-d7, a2-a6
.proc MeasureCharactersRoutine
    subq.w #2,a7
    move.l a0,-[a7]
    move.w d1,-[a7]
    move.w d0,-[a7]
    Trap TextWidth
    move.w [a7]+,d1
    rts
.endproc

;; Finds the rectangle of some of a line's characters, and moves the pen to its bottom right. For a whole line, the
;; right side can be wrong, as D6 doesn't have to be the line's start; <StretchPart> sets it then.
;; In: d3 = the first one's place, d4 = the place after the last one, words, a2 = the line's entry in
;;   <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, with the line's top, bottom and start in <TextRecord::SELECTION>,
;;   a6 = <DoTextFrame>'s frame
;; Out: TextRecord::SELECTION = the rectangle, DoTextFrame::PART_LEFT = its left, a word, Scratch8 = the same, d0-d1 =
;;   changed, d7 = changed, a0-a1 = changed
.proc FindPartBox
    cmp.w [a2],d3
    bhi IsPart
    cmp.w [2,a2],d4
    bcs IsPart
    move.w d4,d7
    bsr.w MeasureLine::MeasureAll
    add.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    bra HasBox
    IsPart:
    move.w d3,d7
    bsr.w MeasureFromLeft
    add.w d0,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.w d4,d7
    bsr.w MeasureFromLeft
    add.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    HasBox:
    lea [TextRecord::SELECTION,a3],a1
    move.w [Rectangle::LEFT,a1],[DoTextFrame::PART_LEFT,a6]
    move.w [Rectangle::LEFT,a1],[Scratch8].w
    move.l [Rectangle::BOTTOM,a1],-[a7]
    Trap MoveTo
    rts
.endproc

;; Finds how far a place in a line is from the line's left end.
;; In: d7 = the place, a word, a2 = the line's entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>
;; Out: d0 = how far, a word, d1 = changed, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MeasureFromLeft
    movem.l d3/d5-d6,-[a7]
    moveq #0,d5
    move.w [a2],d6
    cmp.w d6,d7
    bcs Done
    tst.w [TextRecord::SIZE,a3]
    bpl LastPart
    tst.w [MenuTextSide].w
    beq LastPart

    ; With text that starts at the right, the runs go back from the line's last one, the leftmost. All of each of them
    ; counts, but of the one with the place only what is before it.
    move.w d6,d3
    move.w [a2],d0
    move.w [2,a2],d1
    bsr.w FindRuns
    move.w d7,d0
    NextRun:
    move.w [a0],d6
    cmp.w d6,d3
    bls StartKnown
    move.w d3,d6
    StartKnown:
    cmp.w d6,d7
    bcs WholeRun
    move.w d7,d0
    cmp.w [StyleRun::BYTES,a0],d7
    bls LastPart
    WholeRun:
    move.w [StyleRun::BYTES,a0],d0
    cmp.w [2,a2],d0
    bls EndKnown
    move.w [2,a2],d0
    EndKnown:
    move.w d0,-[a7]
    bsr.w UseRunStyle
    move.w [a7]+,d0
    bsr.w MeasurePart
    add.w d1,d5
    subq.l #StyleRun::BYTES,a0
    bra NextRun
    LastPart:
    bsr.w MeasureLine::MeasureAll
    add.w d0,d5
    Done:
    move.w d5,d0
    movem.l [a7]+,d3/d5-d6
    rts
.endproc

;; Limits two places to the lines that can be seen.
;; In: d3-d4 = the places, words, a3 = the <TextRecord>
;; Out: d3-d4 = the places, d0-d1 = changed, a0 = changed
.proc LimitToView
    lea [TextRecord::VIEW,a3],a0

    ;; Limits them to the lines that touch a rectangle.
    ;; In: a0 = the rectangle
    LimitToBox:
    move.w [a0],d0
    bsr FindLine
    bge NothingSeen
    add.w d0,d0
    blt TopDone
    cmp.w [TextRecord::LINE_STARTS,a3,d0.w],d3
    bcc FirstLimited
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d3
    FirstLimited:
    cmp.w [TextRecord::LINE_STARTS,a3,d0.w],d4
    bcc TopDone
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d4
    TopDone:
    move.w [Rectangle::BOTTOM,a0],d0
    subq.w #1,d0
    bsr FindLine
    addq.w #1,d0
    cmp.w [TextRecord::LINES,a3],d0
    bhi Done
    add.w d0,d0
    cmp.w [TextRecord::LINE_STARTS,a3,d0.w],d3
    bcs FirstDone
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d3
    FirstDone:
    cmp.w [TextRecord::LINE_STARTS,a3,d0.w],d4
    bcs Done
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d4
    Done:
    rts
    NothingSeen:
    move.w d3,d4
    rts
.endproc

;; Finds which line is at a height.
;; In: d0 = the height, in the port's coordinates, a word, a3 = the <TextRecord>
;; Out: d0 = the line's number from 0, a word, or without any lines how far the height is under the top, and the flags
;;   of the comparison with the number of lines, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc FindLine
    movem.l d2/d6-d7/a0,-[a7]
    sub.w [a3],d0
    ext.l d0
    move.w [TextRecord::LINES,a3],d7
    beq Compare
    move.w [TextRecord::LINE_HEIGHT,a3],d1
    tst.w [TextRecord::SIZE,a3]
    bpl AllSame
    tst.w d1
    bmi HasSizes
    AllSame:
    divs d1,d0
    bra Compare
    HasSizes:
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::LINES,a0],a0
    movea.l [a0],a0
    moveq #0,d1
    move.w d7,d2
    NextLine:
    move.w [a0],d6
    andi.w #LINE_HEIGHT_MASK,d6
    add.w d6,d1
    addq.w #LineSize::BYTES,a0
    cmp.w d1,d0
    blt Found
    subq.w #1,d2
    bne NextLine
    Found:
    move.w d7,d0
    sub.w d2,d0
    Compare:
    cmp.w d7,d0
    movem.l [a7]+,d2/d6-d7/a0
    rts
.endproc

;; Inverts <TextRecord::SELECTION>, or has the program do it.
;; In: d0 = the program's routine, which gets the rectangle's address on the stack, or 0, zero = set for 0, a3 = the
;;   <TextRecord>
.proc InvertPart
    pea [TextRecord::SELECTION,a3]
    beq NoHook
    movea.l d0,a0
    jmp [a0]
    NoHook:
    Trap InverRect
    rts
.endproc
