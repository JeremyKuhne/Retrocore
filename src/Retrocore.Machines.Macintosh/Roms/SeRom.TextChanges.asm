; retrocore: style=strict
;; Macintosh SE ROM: TextEdit, the changes of a text ($411352-$41216D)
;;
;; What begins a call, the calls that change the characters or move the text, and the search for where the lines start
;; after a change (<FindLines>).

;; Begins a call that has a trap of its own: <BeginTextCall> for it.
.proc BeginTrap
    moveq #0,d0
.endproc

;; Begins a call: makes its <EditCall> frame, locks the record and the characters, and sets the port up.
;; In: (a7) = the return address of this routine, 4(a7) = that of the call itself, 8(a7) = the <TextRecord>'s handle, or
;;   for <TEDispatch> the <StyleCall> and then the handle, d0 = 0 for a trap of its own, or 1 for <TEDispatch>, a word
;; Out: a6 = the frame, a4 = the <TextRecord>'s handle, a3 = the <TextRecord>, a2 = the address of the parameters before
;;   the handle, a0 = the call's routine for <TEDispatch>, d0 = the place where the selection starts, in the high word,
;;   and where it ends
.proc BeginTextCall
    movea.l [a7]+,a0
    link a6,#EditCall::LOCALS
    movem.l d2-d7/a2-a4,-[a7]
    move.l a0,-[a7]
    tst.w d0
    beq IsOwnTrap
    move.w [EditCall::SELECTOR,a6],d0
    lea [StyleCalls,pc],a0
    add.w d0,d0
    move.w [0,a0,d0.w],d0
    lea [0,a0,d0.w],a0
    move.l a0,d3
    movea.l [EditCall::RECORD_AFTER_SELECTOR,a6],a4
    bra HasRecord
    IsOwnTrap:
    moveq #0,d3
    movea.l [EditCall::RECORD,a6],a4
    HasRecord:
    movea.l a4,a0
    Trap HGetState
    move.b d0,[EditCall::RECORD_FLAGS,a6]
    pea [EditCall::PORT,a6]
    Trap GetPort
    movea.l a4,a0
    Trap HLock
    movea.l [a4],a3
    movea.l [TextRecord::PORT,a3],a2
    move.l a2,-[a7]
    Trap SetPort

    ; What is outside the view is clipped, until <EndTextCall>.
    subq.w #4,a7
    Trap NewRgn
    move.l [a7],[EditCall::CLIP,a6]
    move.l [a7],-[a7]
    Trap GetClip
    pea [TextRecord::VIEW,a3]
    Trap ClipRect
    move.l [DrawingPort::CLIP,a2],-[a7]
    move.l [a7],-[a7]
    Trap SectRgn
    movea.l [TextRecord::PORT,a3],a0
    tst.w [TextRecord::SIZE,a3]
    bmi FontKnown
    move.l [TextRecord::FONT,a3],[DrawingPort::FONT,a0]
    move.l [TextRecord::MODE,a3],[DrawingPort::TEXT_MODE,a0]

    ; What a styled text changes in the port is kept for <TECalTextRoutine::EndTextCall>.
    FontKnown:
    move.w [DrawingPort::FONT,a0],[EditCall::FONT,a6]
    move.w [DrawingPort::STYLE,a0],[EditCall::STYLE,a6]
    move.w [DrawingPort::TEXT_SIZE,a0],[EditCall::SIZE,a6]
    pea [EditCall::COLOR,a6]
    bsr.w GetTextColor
    movea.l [TextRecord::TEXT,a3],a0
    Trap HGetState
    move.b d0,[EditCall::TEXT_FLAGS,a6]
    Trap HLock
    Trap GetHandleSize
    move.w d0,[TextRecord::LENGTH,a3]

    ;; Keeps the selection in the text, and in order.
    ;; In: a3 = the <TextRecord>, a6 = <EditCall>'s frame, d3 = <TEDispatch>'s routine for the call, or 0 without one, a
    ;;   long
    ;; Out: a2 = the address of the parameters before the handle, d0 = as <OrderSelection> gives it, a0 = D3 unless
    ;;   that is 0, d1 = changed
    LimitSelection:
    move.w [TextRecord::LENGTH,a3],d0
    move.w [TextRecord::END,a3],d1
    sub.w d0,d1
    bls EndInside
    move.w d0,[TextRecord::END,a3]
    EndInside:
    move.w [TextRecord::START,a3],d1
    sub.w [TextRecord::END,a3],d1
    bls StartInside
    sub.w d1,[TextRecord::START,a3]
    StartInside:
    bsr OrderSelection
    tst.l d3
    beq OwnTrap
    movea.l d3,a0
    lea [EditCall::PARAMETERS_AFTER_SELECTOR,a6],a2
    bra Done
    OwnTrap:
    lea [EditCall::PARAMETERS,a6],a2
    Done:
    rts
.endproc

;; Does one of the calls for texts with styles: the TEDispatch trap. Its selectors 6 to 9 of *Inside Macintosh*, Volume
;; V, aren't in this ROM, and it doesn't check for them.
;; In: 4(a7) = the <StyleCall>, a word, 6(a7) = the <TextRecord>'s handle, and after it the call's other parameters,
;;   which its routine names
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEDispatch
    moveq #1,d0
    bsr.w BeginTextCall
    jmp [a0]
.endproc

;; Puts the ends of the selection in order.
;; In: a3 = the <TextRecord>
;; Out: d0 = the place where the selection ends, a word, a2 = the address of <TextRecord::START>
;; Keeps: d1-d7, a0-a1, a3-a7
.proc OrderSelection
    lea [TextRecord::START,a3],a2
    move.l [a2],d0
    cmp.w [a2],d0
    bcc Done
    swap d0
    move.l d0,[a2]
    Done:
    rts
.endproc

;; Copies the selection to TextEdit's scrap, and from a styled text to the desk scrap too, with its styles: the TECopy
;; trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECopyRoutine
    bsr.w BeginTrap
    bsr OrderSelection
    sub.w [a2],d0
    move.w d0,[TEScrpLength].w
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    moveq #0,d0
    move.w [a2],d0
    adda.l d0,a0
    movea.l [TEScrpHandle].w,a1
    move.w [TEScrpLength].w,d0
    Trap PtrToXHand
    tst.w [TextRecord::SIZE,a3]
    bpl EndCall

    ; A styled text goes to the desk scrap too. What the scrap's calls give isn't looked at.
    subq.w #4,a7
    Trap ZeroScrap
    addq.l #4,a7
    bsr OrderSelection
    bsr.w CopyStyles
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    moveq #0,d0
    move.w [a2],d0
    adda.w d0,a0
    subq.w #4,a7
    move.w [TEScrpLength].w,d0
    move.l d0,-[a7]
    move.l #TEXT_SCRAP,-[a7]
    move.l a0,-[a7]
    Trap PutScrap
    addq.l #4,a7
    EndCall:
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Puts the selection's styles on the desk scrap, <ScrapStyles>. Without a selection, this does nothing.
;; In: d0 = the selection's start in the high word, and its end in the low word, a3 = the <TextRecord>, a4 = its handle
;; Out: a3 = the <TextRecord>, which can have moved
;; Keeps: d0, d2-d7, a2, a5-a7
.proc CopyStyles
    movem.l d0/d2-d5/a2/a5,-[a7]
    move.w d0,d1
    swap d0
    cmp.w d0,d1
    beq Done
    move.w d0,d5
    bsr.w FindRun
    bsr.w CountRuns
    move.w d0,d2
    mulu #SCRAP_STYLE_BYTES,d0
    addq.l #ScrapStyles::STYLES,d0
    move.l d0,d4
    bsr.w NewTextHandle
    movea.l a0,a4
    movea.l [a0],a0
    move.w d2,[a0]
    lea [ScrapStyles::STYLES,a0],a1
    move.w d5,d0
    bsr.w FindRun
    movea.l a0,a2
    NextRun:
    addq.l #ScrapStyle::HEIGHT,a1
    move.w [StyleRun::STYLE,a2],d0
    bsr.w GetStyle
    addq.l #StyleEntry::HEIGHT,a0
    moveq #STYLE_ENTRY_BYTES - StyleEntry::HEIGHT,d0
    Trap BlockMove
    moveq #0,d0
    move.w [a2],d0
    sub.w d5,d0
    bcc StartKnown
    moveq #0,d0
    StartKnown:
    move.l d0,-[a1]
    adda.w #SCRAP_STYLE_BYTES,a1
    addq.l #StyleRun::BYTES,a2
    subq.w #1,d2
    bne NextRun
    subq.l #4,a7
    move.l d4,-[a7]
    move.l #STYLES_SCRAP,-[a7]
    move.l [a4],-[a7]
    Trap PutScrap
    addq.l #4,a7
    movea.l a4,a0
    Trap DisposHandle
    Done:
    movem.l [a7]+,d0/d2-d5/a2/a5
    rts
.endproc

;; Moves the selection to TextEdit's scrap: the TECut trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECut
    bsr.w BeginTrap
    move.l a4,-[a7]
    Trap TECopy
    move.l a4,-[a7]
    Trap TEDelete
    bra.w TECopyRoutine::EndCall
.endproc

;; Removes the selection: the TEDelete trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEDeleteRoutine
    bsr.w BeginTrap
    bsr.w HideCaret
    bsr RemoveSelection
    bsr.w DrawChange
    bsr.w ShowCaret
    bsr.w ShowSelection
    bra.w TECopyRoutine::EndCall
.endproc

;; Removes the selected characters, without drawing.
;; In: a3 = the <TextRecord>
;; Out: d7 = how many there were, a word, a2 = changed
.proc RemoveSelection
    bsr.w OrderSelection
    move.w d0,d7
    sub.w [a2],d7
    beq Done
    move.w d0,d1
    swap d0
    bsr.w RemoveRuns
    bsr.w PushMunger
    move.w d7,-[a7]
    clr.w -[a7]
    clr.l -[a7]
    clr.l -[a7]
    Trap Munger
    addq.l #4,a7
    sub.w d7,[TextRecord::LENGTH,a3]
    move.w [a2]+,[a2]
    Done:
    rts
.endproc

;; Takes the runs of some characters out, before these are removed, and moves the later runs. For a text without styles,
;; or no characters, this does nothing.
;; In: d0 = the first character's place, d1 = the place after the last one, words, a3 = the <TextRecord>
;; Out: d1 = changed, a0-a1 = changed
;; Keeps: d0, d2-d7, a2-a7
.proc RemoveRuns
    movem.l d0/d2-d6/a2,-[a7]
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.w d0,d5
    sub.w d1,d5
    beq Done

    ; A2 is the run of the character before them, D2 how many runs start after that up to their end, and A0 the last of
    ; these, which starts at their start now.
    move.w d0,d3
    subq.w #1,d0
    bsr.w FindRun
    movea.l a0,a2
    move.w d0,d6
    addq.w #1,d1
    bsr.w CountRuns
    subq.w #1,d0
    move.w d0,d2
    add.w d6,d0
    move.w d0,d6
    moveq #0,d4
    move.w d2,d4
    lsl.l #2,d4 ; times <StyleRun::BYTES>
    adda.l d4,a0
    tst.w d2
    bne HasMore
    bsr.w MoveRuns
    bra Done
    HasMore:
    move.w d3,[a0]
    bsr.w MoveRuns

    ; The runs before it are taken out, but the first one only if they start where it does.
    cmp.w [a2],d3
    beq TakeOut
    addq.l #StyleRun::BYTES,a2
    subq.w #StyleRun::BYTES,d4
    subq.w #1,d2
    beq Done
    TakeOut:
    movea.l a2,a0
    move.w d2,d0
    bsr.w ReleaseStyles
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    moveq #0,d0
    move.w [a0],d0
    addq.w #1,d0
    sub.w d6,d0
    lsl.l #2,d0 ; times <StyleRun::BYTES>
    sub.w d2,[a0]
    movea.l a2,a1
    movea.l a2,a0
    adda.l d4,a0
    Trap BlockMove
    Done:
    movem.l [a7]+,d0/d2-d6/a2
    rts
.endproc

;; Takes some runs off the counts of their styles.
;; In: a0 = the first one's <StyleRun>, d0 = how many, a word, a3 = the <TextRecord>
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc ReleaseStyles
    movea.l a0,a1
    move.w d0,d1
    NextRun:
    move.w [StyleRun::STYLE,a1],d0
    bsr.w GetStyle
    tst.w [a0]
    beq CountRun
    subq.w #1,[a0]
    CountRun:
    addq.l #StyleRun::BYTES,a1
    subq.w #1,d1
    bne NextRun
    rts
.endproc

;; Finds the lines again after a change, and draws those that are different.
;; In: d7 = how many characters fewer there are, a word, a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a3 = the <TextRecord>, which can have moved, d2-d4 = changed, d7 = changed
.proc DrawChange
    moveq #0,d0
    move.w [TextRecord::LINES,a3],d1
    bsr.w GetHeightOfLines
    move.w d0,-[a7]
    bsr.w FindLines
    move.w d2,d3
    moveq #0,d0
    move.w [TextRecord::LINES,a3],d1
    bsr.w GetHeightOfLines

    ; Erases from the end of the last line now to the end of what was the last one.
    move.w [a7]+,d1
    cmp.w d0,d1
    bcs Erased
    lea [TextRecord::SELECTION,a3],a0
    add.w [a3],d1
    move.w d1,[Rectangle::BOTTOM,a0]
    add.w [a3],d0
    move.w d0,[a0]
    move.w #FAR_LEFT,[Rectangle::LEFT,a0]
    move.w #ERASE_RIGHT,[Rectangle::RIGHT,a0]
    move.l a0,-[a7]
    Trap EraseRect
    Erased:
    moveq #TextAction::DRAW,d7
    bra.w DoText
.endproc

;; Finds the word around a place.
;; In: d0 = the place, d2 = one of <WordUse>, words, a3 = the <TextRecord>
;; Out: d0 = the place where the word starts, d1 = the place where it ends, words, d2 = changed, a1 = changed
.proc FindWord
    move.l [FindWordVector].w,-[a7]
    rts

    ;; What <FindWordVector> holds.
    Standard:
    swap d2
    move.w d0,d2
    move.w d0,d1
    beq LookOn
    bsr LookBack
    LookOn:
    bclr #LOOKS_BACK_BIT,d2
    NextCharacter:
    cmp.w [TextRecord::LENGTH,a3],d1
    bcc EndFound
    movea.w d1,a1
    bsr CallWordBreak
    bne EndFound
    addq.w #1,d1
    bra NextCharacter
    EndFound:
    rts
    LookBack:
    bset #LOOKS_BACK_BIT,d2
    NextBack:
    subq.w #1,d0
    movea.w d0,a1
    bsr CallWordBreak
    bne StartFound
    tst.w d0
    beq Done
    bra NextBack
    StartFound:
    addq.w #1,d0
    Done:
    rts
.endproc

;; Asks the text's routine if a character ends a word.
;; In: a1 = the character's place, a word, d2 = the <WordUse> in the high word, a3 = the <TextRecord>
;; Out: zero = clear if it does
;; Keeps: d0-d7, a0-a7
.proc CallWordBreak
    movem.l d0/a0-a1,-[a7]
    move.w a1,d0
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    movea.l [TextRecord::WORD_BREAK,a3],a1
    jsr [a1]
    movem.l [a7]+,d0/a0-a1
    rts
.endproc

;; Finds if a character ends a word: a space or a control character. It is what <TextRecord::WORD_BREAK> has at first.
;; The number in the first instruction is also used as a mask by other routines.
;; In: a0 = the text, d0 = the character's place, a word
;; Out: d0 = whether it does, a Boolean in the low byte, and the zero flag for it
;; Keeps: d1-d7, a0-a7
.proc IsWordEnd
    andi.l #$FFFF,d0
    cmpi.b #' ',[0,a0,d0.l]
    sls d0
    tst.b d0
    rts
.endproc

;; Finds how wide the characters from the line's start are. Nothing calls it.
;; In: d6 = the line's start, d7 = the place after the last one, words, a3 = the <TextRecord>
;; Out: d0 = the width, a word, d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc MeasureUpTo
    movem.l d6-d7,-[a7]
    bsr.w MeasureLine
    movem.l [a7]+,d6-d7
    rts
.endproc

;; Finds how many characters fit in a width.
;; In: d6 = the first one's place, d7 = the place after the last one, d4 = the width, words, a3 = the <TextRecord>
;; Out: d0 = 0 if all fit, a word, d1 = the place after the last one that does, or after the first one that doesn't, a
;;   word, d4 = what is left of the width, a0-a1 = changed
;; Keeps: d2-d3, d5-d7, a2-a7
.proc FitPart
    movem.l d2-d3/d5/a2,-[a7]
    tst.w [TextRecord::SIZE,a3]
    bmi HasStyles
    move.w d7,d0
    move.w d6,d1
    bsr.w FitInFont
    add.w d6,d1
    bra.w Done
    HasStyles:
    move.w d6,d5
    move.w d6,d3
    move.w d3,d0
    bsr.w FindRun
    movea.l a0,a2
    move.w d7,d1
    bsr.w CountRuns
    move.w d0,d2
    NextRun:
    movea.l a2,a0
    bsr.w UseRunStyle
    addq.l #StyleRun::BYTES,a2
    movea.l a2,a0
    move.w [a0],d0
    cmp.w d0,d7
    bcc EndKnown
    move.w d7,d0
    EndKnown:
    move.w d3,d1
    move.w d0,d3
    bsr.w FitInFont
    add.w d1,d5
    tst.w d0
    bne HasPlace
    subq.w #1,d2
    bne NextRun
    HasPlace:
    move.w d5,d1
    Done:
    movem.l [a7]+,d2-d3/d5/a2
    rts
.endproc

;; Finds how many characters fit in a width, in the port's font.
;; In: d1 = the first one's place, d0 = the place after the last one, d4 = the width, words, a3 = the <TextRecord>
;; Out: d0 = 0 if all fit, a word, d1 = how many do, or one more, a word, d4 = what is left of the width, d2 = its low
;;   word, a long, a0-a1 = changed
;; Keeps: d3, d5-d7, a2-a7
.proc FitInFont
    move.w d2,-[a7]
    sub.w d1,d0
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    adda.w d1,a0
    move.w d4,d1
    moveq #0,d2
    bsr.w FindCharacter
    sub.w d0,d4
    swap d0
    move.w [a7]+,d2
    rts
.endproc

;; Finds where the line after a line starts.
;; In: d6 = the place where the line starts, a word, a3 = the <TextRecord>
;; Out: d0 = the place where the next one does, or the text ends, a word, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindLineEnd
    move.l [FindLineEndVector].w,-[a7]
    rts

    ;; What <FindLineEndVector> holds.
    Standard:
    movem.l d1-d7/a1-a2,-[a7]
    move.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],d4
    sub.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],d4
    subq.w #1,d4
    suba.l a2,a2
    move.w d6,d7
    moveq #0,d3
    moveq #0,d5

    ; Adds word for word, until the line is too wide, a return, or the end of the text. D4 is the room that is left, A2
    ; how many words fit, and D5 where the last one of these ends.
    NextWord:
    move.w d7,d0
    moveq #WordUse::LINE_END,d2
    bsr.w FindWord
    move.w d1,d7
    tst.b [TextRecord::RETURN_ONLY,a3]
    bne Fits
    bsr.w FitPart
    tst.w d0
    bne LineFull
    Fits:
    move.w d7,d5
    addq.w #1,a2
    cmp.w [TextRecord::LENGTH,a3],d7
    beq Done
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    and.l [IsWordEnd + 2,pc],d7
    cmpi.b #RETURN_CHARACTER,[0,a0,d7.l]
    bne NextPart
    addq.w #1,d5
    bra Done
    NextPart:
    move.w d7,d6
    addq.w #1,d7
    bra NextWord
    LineFull:
    move.w a2,d0
    beq CutWord
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0

    ; The spaces after the last word that fits stay on the line.
    SkipSpaces:
    addq.w #1,d5
    cmp.w [TextRecord::LENGTH,a3],d5
    bcc Done
    cmpi.b #' ',[0,a0,d5.w]
    beq SkipSpaces
    bra Done

    ; A word that is too wide for a line by itself is cut.
    CutWord:
    subq.w #1,d1
    move.w d1,d5
    Done:
    move.w d5,d0
    movem.l [a7]+,d1-d7/a1-a2
    rts
.endproc

;; Breaks a text into lines after a change.
;; In: d7 = how many characters fewer there are, a word, or <ALL_LINES>, a3 = the <TextRecord>, a4 = its handle, with
;;   <TextRecord::START> where the text changed and <TextRecord::END> where the part that was replaced ended, the same
;;   place if characters were only taken out, or the selection's end if they were put in before it
;; Out: a3 = the <TextRecord>, which can have moved, d2 = the place from which on it has to be drawn, d4 = the place up
;;   to which it has, words
;; Keeps: d3, d5-d7, a2, a4-a7
.proc FindLines
    move.l [TERecal].w,-[a7]
    rts

    ;; What <TERecal> holds.
    Standard:
    link a6,#FindLinesFrame::LOCALS
    movem.l d3/d5-d6/a2,-[a7]
    move.w [TextRecord::LINES,a3],[FindLinesFrame::OLD_LINES,a6]
    clr.w [TextRecord::LINES,a3]
    clr.w [FindLinesFrame::FIRST_CHANGED,a6]
    move.w [TextRecord::LENGTH,a3],[FindLinesFrame::LAST_CHANGED,a6]
    tst.w [TextRecord::LENGTH,a3]
    beq.w HasLines
    lea [TextRecord::LINE_STARTS,a3],a2
    moveq #WordUse::LINE_START,d2
    move.w [TextRecord::START,a3],d0
    bsr.w FindWord

    ; Finds the line that the word before the change is in. The lines before it stay as they are.
    move.w d0,d3
    NextOld:
    move.w [a2]+,d6
    move.w d6,[FindLinesFrame::FIRST_CHANGED,a6]
    cmp.w [a2],d3
    bcs InLine
    beq AtLineStart
    addq.w #1,[TextRecord::LINES,a3]
    bra NextOld
    InLine:
    bsr.w FindLineEnd
    cmp.w d0,d3
    bcc StartChosen
    ChooseStart:
    tst.b [LineBreakStart].w
    bgt StartChosen
    blt EndFound
    move.w [TextRecord::START,a3],d3

    ; Lines at the left are only drawn from the change on.
    StartChosen:
    tst.w [TextRecord::JUSTIFICATION,a3]
    bne EndFound
    tst.w [MenuTextSide].w
    bne EndFound
    move.w d3,[FindLinesFrame::FIRST_CHANGED,a6]
    beq EndFound
    subq.w #1,[FindLinesFrame::FIRST_CHANGED,a6]
    bra EndFound
    AtLineStart:
    bsr.w FindLineEnd
    cmp.w d0,d3
    bne StartChosen
    move.w d3,[FindLinesFrame::FIRST_CHANGED,a6]
    bra ChooseStart
    EndFound:
    move.w d0,d3
    tst.w d7
    ble IsMore
    bsr FindFewerLines
    bra HasLines
    IsMore:
    bsr.w FindMoreLines
    HasLines:
    bsr.w FindLineSizes
    move.w [FindLinesFrame::LAST_CHANGED,a6],d4
    move.w [FindLinesFrame::FIRST_CHANGED,a6],d2
    movem.l [a7]+,d3/d5-d6/a2
    unlk a6
    rts
.endproc

;; Goes on for <FindLines> if there are fewer characters: writes the lines over the old ones.
;; In: d3 = the place where the next line starts, d7 = how many characters fewer there are, words, a2 = the next line's
;;   entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a6 = <FindLinesFrame>'s frame
;; Out: d0 = changed, d3 = changed, d6 = changed, a0-a2 = changed
.proc FindFewerLines
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a1
    NextLine:
    cmp.w [TextRecord::END,a3],d3
    bls StoreLine
    move.l a2,[FindLinesFrame::REST,a6]
    move.w [a2],d0
    sub.w d3,d0
    cmp.w d0,d7
    beq RestIsSame

    ; After a return, the lines are the same again in any case.
    cmpi.b #RETURN_CHARACTER,[-1,a1,d3.w]
    bne StoreLine
    movea.l a2,a0
    move.w d3,d0
    add.w d7,d0
    NextOld:
    cmp.w [a0]+,d0
    bhi NextOld
    subq.w #2,a0
    move.l a0,[FindLinesFrame::REST,a6]
    bra RestIsSame
    StoreLine:
    addq.w #1,[TextRecord::LINES,a3]
    move.w d3,[a2]+
    move.w d3,d6
    cmp.w [TextRecord::LENGTH,a3],d6
    bcc Done
    bsr.w FindLineEnd
    move.w d0,d3
    bra NextLine

    ; The line starts where one did before, but for the change, so the rest only moves. If there are fewer lines now,
    ; all have to be drawn.
    RestIsSame:
    movea.l a2,a0
    movea.l [FindLinesFrame::REST,a6],a0
    cmpa.l a2,a0
    beq EndKnown
    move.w [TextRecord::LENGTH,a3],d3
    EndKnown:
    move.w d3,[FindLinesFrame::LAST_CHANGED,a6]
    MoveNext:
    addq.w #1,[TextRecord::LINES,a3]
    move.w [a0]+,d0
    sub.w d7,d0
    move.w d0,[a2]
    move.w [a2]+,d6
    cmp.w [TextRecord::LENGTH,a3],d6
    bcs MoveNext
    Done:
    rts
.endproc

;; Goes on for <FindLines> if there aren't fewer characters: collects the new lines in a block, and puts them in the
;; place of the old ones then.
;; In: d3 = the place where the next line starts, d7 = how many characters fewer there are, words, a2 = the next line's
;;   entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a4 = its handle, a6 = <FindLinesFrame>'s frame
;; Out: a3 = the <TextRecord>, which can have moved, d0-d1 = changed, d3 = changed, d5-d6 = changed, a0-a2 = changed
.proc FindMoreLines
    movem.l d2/d4,-[a7]
    moveq #0,d5
    move.w [TextRecord::END,a3],d4
    sub.w d7,d4
    suba.l a3,a2 ; the record can move
    move.l #LINE_BLOCK_BYTES,d0
    move.l d0,d2
    bsr.w NewTextHandle
    Trap HLock
    movea.l [a0],a1
    move.l a0,[FindLinesFrame::NEW_LINES,a6]
    adda.l a3,a2
    move.l a2,[FindLinesFrame::REST,a6]
    NextLine:
    cmp.w d4,d3
    bls StoreLine
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0

    ; After a return, the lines are the same again in any case.
    cmpi.b #RETURN_CHARACTER,[-1,a0,d3.w]
    bne CheckOld
    movea.l a2,a0
    move.w d3,d0
    add.w d7,d0
    NextOld:
    cmp.w [a0]+,d0
    bhi NextOld
    subq.w #2,a0
    move.l a0,[FindLinesFrame::REST,a6]
    bra RestIsSame
    CheckOld:
    move.w [0,a2,d5.l],d0
    sub.w d3,d0
    cmp.w d0,d7
    bne StoreLine
    add.l d5,[FindLinesFrame::REST,a6]
    bra RestIsSame

    ; D5 is the bytes of new lines, and D2 those that the block has room for.
    StoreLine:
    cmp.l d5,d2
    bgt HasRoom
    movea.l [FindLinesFrame::NEW_LINES,a6],a0
    Trap HUnlock
    addi.l #LINE_BLOCK_BYTES,d2
    move.l d2,d0
    suba.l [a0],a1
    bsr.w ResizeTextHandle
    Trap HLock
    adda.l [a0],a1
    HasRoom:
    move.w d3,[a1]+
    move.w d3,d6
    addq.w #1,[TextRecord::LINES,a3]
    addq.l #2,d5
    cmp.w [TextRecord::LENGTH,a3],d6
    bcs GoOn
    move.w [FindLinesFrame::OLD_LINES,a6],d0
    addq.w #1,d0
    add.w d0,d0
    lea [TextRecord::LINE_STARTS,a3,d0.w],a0
    move.l a0,[FindLinesFrame::REST,a6]
    bra PutIn
    GoOn:
    bsr.w FindLineEnd
    move.w d0,d3
    bra NextLine

    ; The line starts where one did before, but for the change, so the rest only moves. If the number of lines is
    ; another one now, all have to be drawn. Without new lines nothing is taken out: if lines went away up to a return,
    ; their old starts stay in the table, a mistake.
    RestIsSame:
    move.w d3,[FindLinesFrame::LAST_CHANGED,a6]
    tst.l d5
    beq.w FreeBlock
    move.l [FindLinesFrame::REST,a6],d0
    sub.l a2,d0
    sub.l d5,d0
    beq PutIn
    move.w [TextRecord::LENGTH,a3],d3
    PutIn:
    move.w d3,[FindLinesFrame::LAST_CHANGED,a6]
    movea.l a4,a0
    Trap HUnlock
    subq.l #4,a7
    move.l a4,-[a7]
    move.l a2,d0
    sub.l a3,d0
    move.l d0,-[a7]
    clr.l -[a7]
    move.l [FindLinesFrame::REST,a6],d0
    sub.l a2,d0
    move.l d0,-[a7]
    movea.l [FindLinesFrame::NEW_LINES,a6],a0
    move.l [a0],-[a7]
    move.l d5,-[a7]
    suba.l a3,a2
    Trap Munger
    addq.l #4,a7
    movea.l a4,a0
    Trap HLock
    movea.l [a4],a3
    adda.l a3,a2
    adda.l d5,a2
    FreeBlock:
    movea.l [FindLinesFrame::NEW_LINES,a6],a0
    Trap DisposHandle
    cmp.w [TextRecord::LENGTH,a3],d6
    bcc Done
    MoveNext:
    addq.w #1,[TextRecord::LINES,a3]
    sub.w d7,[a2]
    move.w [a2]+,d6
    cmp.w [TextRecord::LENGTH,a3],d6
    bcs MoveNext
    Done:
    movem.l [a7]+,d2/d4
    rts
.endproc

;; Finds the heights of a styled text's lines again, and has the lines drawn from the first one that is higher or lower
;; than before. For a text without styles, this does nothing. A line whose height is negative keeps it, as a program has
;; set it.
;; In: a3 = the <TextRecord>, a6 = <FindLinesFrame>'s frame
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc FindLineSizes
    movem.l d2-d5/a2/a4,-[a7]
    tst.w [TextRecord::SIZE,a3]
    bpl.w Done
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::LINES,a0],a0
    Trap GetHandleSize
    move.w d0,d3
    asr.w #2,d3 ; by <LineSize::BYTES>: how many lines had a size before
    moveq #0,d0
    move.w [TextRecord::LINES,a3],d0
    addq.l #1,d0
    lsl.l #2,d0
    bsr.w ResizeTextHandle
    movea.l [StyledText::STYLES,a3],a1
    movea.l [a1],a1
    movea.l [TextStyles::LINES,a1],a4
    movea.l [a4],a4
    tst.w [TextRecord::LENGTH,a3]
    bne HasText
    movea.l [TextRecord::PORT,a3],a0

    ; Without characters, the one line is as high as the system's font.
    move.w [DrawingPort::FONT,a0],-[a7]
    clr.w [DrawingPort::FONT,a0]
    bsr.w MeasureFont
    move.w d1,[a4]+
    move.w d0,[a4]
    movea.l [TextRecord::PORT,a3],a0
    move.w [a7]+,[DrawingPort::FONT,a0]
    bra.w Done
    HasText:
    movea.l [TextStyles::TABLE,a1],a0
    movea.l [a0],a0
    lea [TextStyles::STARTS,a1],a1
    lea [TextRecord::LINE_STARTS,a3],a2

    ; D1 is the largest height in the line, D2 the line's number, D4 the first line whose height changed, or -1, and D5
    ; the line's old height.
    moveq #0,d1
    moveq #0,d2
    moveq #-1,d4
    move.w [a4],d5
    NextRun:
    move.w [StyleRun::STYLE,a1],d0
    mulu #STYLE_ENTRY_BYTES,d0
    cmp.w [StyleEntry::HEIGHT,a0,d0.l],d1
    bge HasSize
    move.w [StyleEntry::HEIGHT,a0,d0.l],d1
    cmp.w d2,d3
    ble SetSize
    tst.w [a4]
    bmi HasSize ; it is the program's
    SetSize:
    move.w d1,[a4]
    move.w [StyleEntry::ASCENT,a0,d0.l],[LineSize::ASCENT,a4]
    HasSize:
    move.w [2,a2],d0
    cmp.w [StyleRun::BYTES,a1],d0
    bcs LineDone
    beq SkipRun
    addq.l #StyleRun::BYTES,a1
    bra NextRun
    SkipRun:
    addq.l #StyleRun::BYTES,a1
    LineDone:
    addq.l #2,a2
    tst.l d4
    bpl CountLine
    cmp.w [a4],d5
    beq CountLine
    moveq #0,d4
    move.w d2,d4
    CountLine:
    addq.l #LineSize::BYTES,a4
    move.w [a4],d5
    moveq #0,d1
    addq.w #1,d2
    cmp.w [TextRecord::LINES,a3],d2
    bcs NextRun
    move.l [-LineSize::BYTES,a4],[a4] ; the end has the last line's
    tst.l d4
    bmi Done
    move.w [TextRecord::LENGTH,a3],[FindLinesFrame::LAST_CHANGED,a6]
    add.w d4,d4
    move.w [TextRecord::LINE_STARTS,a3,d4.w],d0
    cmp.w [FindLinesFrame::FIRST_CHANGED,a6],d0
    bcc Done
    move.w d0,[FindLinesFrame::FIRST_CHANGED,a6]
    Done:
    movem.l [a7]+,d2-d5/a2/a4
    rts
.endproc

;; Draws the caret, if the text is active and the selection is an insertion point.
;; In: a3 = the <TextRecord>
;; Keeps: d1-d7, a2-a7
.proc ShowCaret
    tst.b [TextRecord::ACTIVE,a3]
    beq.w HideCaret::Done
    move.w [TextRecord::START,a3],d0
    cmp.w [TextRecord::END,a3],d0
    bne HideCaret::Done
    st [TextRecord::CARET_STATE + 1,a3]

    ; <TEKeyRoutine> goes on here, for a caret that has moved.
    Show:
    tst.b [TextRecord::CARET_STATE,a3]
    bne HideCaret::Done
    st [TextRecord::CARET_STATE,a3]
    Invert:
    bra HideCaret::InvertCaret
.endproc

;; Takes the caret away, if it is drawn.
;; In: a3 = the <TextRecord>
;; Keeps: d0-d7, a2-a7
.proc HideCaret
    tst.b [TextRecord::ACTIVE,a3]
    beq.w Done
    sf [TextRecord::CARET_STATE + 1,a3]
    tst.b [TextRecord::CARET_STATE,a3]
    beq Done
    sf [TextRecord::CARET_STATE,a3]

    ;; Inverts the caret.
    InvertCaret:
    movem.l d0-d7,-[a7]
    move.w [TextRecord::START,a3],d3
    move.w d3,d4
    moveq #TextAction::CARET,d7
    bsr.w DoText
    move.l [TextRecord::CARET_HOOK,a3],d0
    bsr.w InvertPart
    movem.l [a7]+,d0-d7
    Done:
    rts
.endproc

;; Shows the selection of a text, or has <TEIdleRoutine> show the caret: the TEActivate trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEActivateRoutine
    bsr.w BeginTrap
    tst.b [TextRecord::ACTIVE,a3]
    bne EndCall
    move.w [TextRecord::START,a3],d0
    cmp.w [TextRecord::END,a3],d0
    bne Invert
    st [TextRecord::CARET_STATE + 1,a3]
    Invert:
    st [TextRecord::ACTIVE,a3]
    bsr.w InvertSelection
    EndCall:
    bra TEIdleRoutine::EndCall
.endproc

;; Takes the selection or the caret of a text away: the TEDeactivate trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEDeactivateRoutine
    bsr.w BeginTrap
    tst.b [TextRecord::ACTIVE,a3]
    beq TEIdleRoutine::EndCall
    bsr HideCaret
    bsr.w InvertSelection
    sf [TextRecord::ACTIVE,a3]
    bra TEIdleRoutine::EndCall
.endproc

;; Has the caret of a text blink: the TEIdle trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEIdleRoutine
    bsr.w BeginTrap
    tst.b [TextRecord::CARET_STATE + 1,a3]
    beq EndCall
    subq.w #4,a7
    Trap TickCount
    movea.l [a7]+,a0
    cmpa.l [TextRecord::CARET_TICKS,a3],a0
    bcs EndCall
    adda.l [CaretTime].w,a0
    move.l a0,[TextRecord::CARET_TICKS,a3]
    bsr HideCaret::InvertCaret
    not.b [TextRecord::CARET_STATE,a3]
    EndCall:
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Replaces the selection by TextEdit's scrap, or in a styled text by the text on the desk scrap, in the style of what
;; was there: the TEPaste trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEPaste
    bsr.w BeginTrap
    moveq #0,d7
    bsr.w PasteText
    bra TEIdleRoutine::EndCall
.endproc

;; Does <TEPaste> and <TEStylePaste>.
;; In: d7 = 1 to take the styles too, or 0, a word, a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a3 = the <TextRecord>, which can have moved
.proc PasteText
    tst.w [TextRecord::SIZE,a3]
    bpl NoStyles
    moveq #0,d0
    bsr.w NewTextHandle
    move.l a0,d6
    move.l a0,-[a7]

    ; Gets the text on the desk scrap in the new block; where it is there isn't needed.
    subq.l #4,a7
    movea.l a7,a1
    subq.l #4,a7
    move.l a0,-[a7]
    move.l #TEXT_SCRAP,-[a7]
    move.l a1,-[a7]
    Trap GetScrap
    move.l [a7]+,d0
    addq.l #4,a7
    tst.l d0
    ble NoText
    move.l d0,d5
    movea.l d6,a0
    Trap HLock
    move.l [a0],d6
    bsr.w ReplaceSelection
    NoText:
    movea.l [a7]+,a0
    Trap DisposHandle
    bra Done
    NoStyles:
    movea.l [TEScrpHandle].w,a0
    Trap HLock
    move.l [a0],d6
    moveq #0,d5
    move.w [TEScrpLength].w,d5
    bsr ReplaceSelection
    movea.l [TEScrpHandle].w,a0
    Trap HUnlock
    Done:
    rts
.endproc

;; Replaces the selection by the text on the desk scrap with its styles: the call <StyleCall::PASTE>. Without styles
;; there, or for a text without styles, this is <TEPaste>.
;; In: a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TEStylePaste
    moveq #1,d7
    bsr PasteText
    moveq #2 + 4,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Replaces the selection by characters, and draws them.
;; In: d6 = their address, d5 = how many there are, longs, d7 = 1 to take the styles from the desk scrap, or 0, a word,
;;   a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a3 = the <TextRecord>, which can have moved
.proc ReplaceSelection
    move.w d7,-[a7]
    bsr.w HideCaret
    bsr.w InvertSelection
    tst.w [TextRecord::SIZE,a3]
    bpl StylesDone
    tst.w [a7]
    beq NoStyles
    bsr.w PasteStyles
    bra StylesDone
    NoStyles:
    bsr.w GiveStyle
    StylesDone:
    bsr.w OrderSelection
    move.w d0,d7
    sub.w [a2],d7
    bsr.w PushMunger
    move.w d7,-[a7]
    clr.w -[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    Trap Munger
    addq.l #4,a7
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    sub.w d7,[TextRecord::LENGTH,a3]
    add.w d5,[TextRecord::LENGTH,a3]
    sub.w d5,d7
    bsr.w DrawChange
    lea [TextRecord::START,a3],a0
    add.w d5,[a0]
    move.w [a0]+,[a0]
    bsr.w ShowCaret
    bsr.w ShowSelection
    addq.l #2,a7
    rts
.endproc

;; Gives the characters that are to replace the selection the styles on the desk scrap, or <GiveStyle>'s if there are
;; none.
;; In: d5 = how many characters there are, a long, a3 = the <TextRecord>, a4 = its handle
;; Out: a3 = the <TextRecord>, which can have moved, d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2, a4-a7
.proc PasteStyles
    tst.w [TextRecord::SIZE,a3]
    bpl.w Done
    movem.l d2-d6/a2/a4,-[a7]
    bsr.w OrderSelection
    move.w d0,d4
    swap d0
    moveq #0,d3
    move.w d0,d3
    moveq #0,d0
    bsr.w NewTextHandle
    movea.l a0,a4
    move.l a0,-[a7]
    subq.l #4,a7
    movea.l a7,a1
    subq.l #4,a7
    move.l a0,-[a7]
    move.l #STYLES_SCRAP,-[a7]
    move.l a1,-[a7]
    Trap GetScrap
    move.l [a7]+,d0
    addq.l #4,a7
    tst.l d0
    bpl HasScrap
    bsr.w GiveStyle
    bra.w FreeBlock
    HasScrap:
    movea.l a4,a0
    Trap HLock

    ; Takes the selection's runs out, splits the run at its start, and puts one in for each of the scrap's. D3 is the
    ; selection's start, D2 how many the scrap has, and D4 the number of the last new run.
    move.w d3,d0
    move.w d4,d1
    bsr.w RemoveRuns
    move.w d3,d0
    subq.w #1,d0
    bsr.w FindRun
    move.w d0,d4
    movea.l [a4],a4
    move.w [a4],d2
    lea [ScrapStyles::STYLES,a4],a4
    move.w d3,d0
    bsr.w SplitRun
    add.w d2,d4
    addq.l #StyleRun::BYTES,a0
    bsr.w InsertRuns
    movea.l a0,a2
    movea.l [StyledText::STYLES,a3],a0
    Trap HLock
    NextStyle:
    move.l [a4],d1
    add.l d3,d1
    cmpi.l #$FFFF,d1 ; more than a text can have
    bhi CountStyle
    move.w d1,-[a7]

    ; This compares from the scrap's <ScrapStyle::ASCENT> on, and not from the font, so that a style that is there
    ; already isn't found: a mistake. It should go by A0 as below.
    movea.l a4,a0
    bsr.w FindStyle
    tst.l d0
    bne HasStyle
    movea.l a4,a0
    addq.l #ScrapStyle::HEIGHT - StyleEntry::HEIGHT,a0
    move.w #1,[a0] ; <StyleEntry::COUNT>, over the start's low word
    bsr.w AddStyle
    HasStyle:
    move.w [a7]+,d1
    move.w d1,[a2]+
    move.w d0,[a2]+
    CountStyle:
    adda.w #SCRAP_STYLE_BYTES,a4
    subq.w #1,d2
    bne NextStyle
    subq.w #StyleRun::BYTES,a2
    movea.l [StyledText::STYLES,a3],a0
    Trap HUnlock
    movea.l a2,a0
    move.w d4,d0
    bsr.w MoveRuns
    bsr.w JoinRuns
    FreeBlock:
    movea.l [a7]+,a0
    Trap DisposHandle
    movem.l [a7]+,d2-d6/a2/a4
    Done:
    rts
.endproc

;; Makes room for runs, and locks the <TextStyles>.
;; In: a0 = the <StyleRun> to put them before, d2 = how many, a word, a3 = the <TextRecord>
;; Out: a0 = the first new one's address, d0-d1 = changed, a1 = changed
;; Keeps: d2-d7, a2-a7
.proc InsertRuns
    movem.l d2-d3/a2,-[a7]
    movea.l a0,a2
    movea.l [StyledText::STYLES,a3],a0
    Trap HUnlock
    movea.l [a0],a1
    moveq #1,d0
    add.w [a1],d0
    add.w d2,[a1]
    lsl.l #2,d0 ; times <StyleRun::BYTES>
    move.l d0,d3
    addi.l #TextStyles::STARTS,d0
    lea [TextStyles::STARTS,a1],a1
    suba.l a1,a2 ; the block can move
    sub.l a2,d3 ; the bytes after the place
    ext.l d2
    lsl.l #2,d2
    add.l d2,d0
    bsr.w ResizeTextHandle
    movea.l [a0],a1
    lea [TextStyles::STARTS,a1],a1
    adda.l a2,a1
    Trap HLock
    movea.l a1,a0
    adda.l d2,a1
    move.l d3,d0
    Trap BlockMove
    movem.l [a7]+,d2-d3/a2
    rts
.endproc

;; Makes two runs of the same style from one, unless the next one starts at the place anyway.
;; In: a0 = the <StyleRun>, d0 = the place where the second one starts, a word, a3 = the <TextRecord>
;; Out: a0 = the first one, which can have moved, d0-d1 = changed, a1 = changed
;; Keeps: d2-d7, a2-a7
.proc SplitRun
    move.l d2,-[a7]
    movea.l a0,a1
    addq.l #StyleRun::BYTES,a0
    cmp.w [a0],d0
    beq Done
    move.w d0,-[a7]
    moveq #1,d2
    bsr InsertRuns
    movea.l a0,a1
    subq.w #StyleRun::BYTES,a1
    move.w [a7]+,[a0]
    move.w [StyleRun::STYLE,a1],d0
    move.w d0,[StyleRun::STYLE,a0]
    bsr.w GetStyle
    addq.w #1,[a0]
    Done:
    move.l [a7]+,d2
    movea.l a1,a0
    rts
.endproc

;; Finds a style in a text's table, and counts one run more for it.
;; In: a0 = a <StyleEntry> with what to look for from <StyleEntry::FONT> on, a3 = the <TextRecord>
;; Out: d0 = the style's number, a word, with 1 in the high word, or 0, a0 = its <StyleEntry> if it is there, and else
;;   changed, d1 = changed, a1 = changed
;; Keeps: d2-d7, a2-a7
.proc FindStyle
    move.l d2,-[a7]
    movea.l [StyledText::STYLES,a3],a1
    movea.l [a1],a1
    move.w [TextStyles::STYLES,a1],d2
    movea.l [TextStyles::TABLE,a1],a1
    movea.l [a1],a1
    lea [StyleEntry::FONT,a0],a0
    move.w d2,d1
    NextStyle:
    tst.w [a1]
    beq SkipStyle ; without runs
    bsr.w CompareStyles
    tst.w d0
    beq Found
    SkipStyle:
    adda.w #STYLE_ENTRY_BYTES,a1
    subq.w #1,d1
    bne NextStyle
    moveq #0,d0
    bra Done
    Found:
    moveq #1,d0
    swap d0
    sub.w d1,d2
    move.w d2,d0
    addq.w #1,[a1]
    movea.l a1,a0
    Done:
    move.l [a7]+,d2
    rts
.endproc

;; Finds if two styles are the same.
;; In: a0 = the first one's <TextLook>, a1 = the second one's <StyleEntry>
;; Out: d0 = 0 if they are, a word
;; Keeps: d1-d7, a0-a7
.proc CompareStyles
    movem.l a0-a1,-[a7]
    lea [StyleEntry::FONT,a1],a1
    moveq #TEXT_LOOK_BYTES,d0
    NextByte:
    cmpm.b [a0]+,[a1]+
    bne Done
    subq.w #1,d0
    bne NextByte
    Done:
    movem.l [a7]+,a0-a1
    rts
.endproc

;; Puts a style in a text's table, in the place of one without runs if there is one.
;; In: a0 = the <StyleEntry>, a3 = the <TextRecord>
;; Out: d0 = its number, a word, d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc AddStyle
    movem.l d2-d3/a2,-[a7]
    movea.l [StyledText::STYLES,a3],a1
    movea.l [a1],a2
    move.w [TextStyles::STYLES,a2],d0
    move.w d0,d3
    movea.l [TextStyles::TABLE,a2],a1
    movea.l [a1],a1
    NextStyle:
    tst.w [a1]
    beq HasPlace
    adda.w #STYLE_ENTRY_BYTES,a1
    subq.w #1,d0
    bne NextStyle
    move.l a0,-[a7]
    addq.w #1,[TextStyles::STYLES,a2]
    movea.l [TextStyles::TABLE,a2],a0
    Trap GetHandleSize
    move.l d0,d2
    addi.l #STYLE_ENTRY_BYTES,d0
    movea.l a0,a2
    bsr.w ResizeTextHandle
    movea.l [a7]+,a0
    movea.l [a2],a1
    adda.l d2,a1
    moveq #0,d0
    HasPlace:
    sub.w d0,d3
    moveq #STYLE_ENTRY_BYTES,d0
    Trap BlockMove
    move.w d3,d0
    movem.l [a7]+,d2-d3/a2
    rts
.endproc

;; Pushes the room for <MungerRoutine>'s result and its first three parameters, for bytes from the selection's start on.
;; In: a3 = the <TextRecord>
;; Out: (a7) = 0, for no bytes to find, 4(a7) = the place, 8(a7) = the characters' handle, 12(a7) = the room, longs,
;;   a0-a1 = changed
.proc PushMunger
    movea.l [a7]+,a1
    movea.l [TextRecord::TEXT,a3],a0
    Trap HUnlock
    subq.l #4,a7
    move.l a0,-[a7]
    move.w [TextRecord::START,a3],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    jmp [a1]
.endproc

;; Puts characters in before the selection, without drawing, in the style of the character before it.
;; In: d6 = their address, d5 = how many there are, longs, d7 = 0, a word, a3 = the <TextRecord>
;; Out: d7 = how many characters fewer there are, a word, d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d6, a2-a6
.proc InsertCharacters
    bsr PushMunger
    clr.l -[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    Trap Munger
    addq.l #4,a7
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    add.w d5,[TextRecord::LENGTH,a3]
    sub.w d5,d7
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.w [TextRecord::START,a3],d0
    subq.w #1,d0
    bsr.w FindRun
    bsr.w MoveRuns
    Done:
    rts
.endproc

;; Puts characters in before the selection: the TEInsert trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEInsert
    bsr.w BeginTrap
    bsr.w HideCaret
    bsr.w InvertSelection
    moveq #0,d7
    movem.l [a2]+,d5-d6
    bsr InsertCharacters
    bsr.w DrawChange
    add.w d5,[TextRecord::START,a3]
    add.w d5,[TextRecord::END,a3]
    bsr.w ShowCaret
    bsr.w InvertSelection
    EndCall:
    moveq #4 + 4 + 4,d0
    bra.w TECalTextRoutine::EndTextCall
.endproc

;; Handles a key: the TEKey trap. A character replaces the selection, and the backspace key removes it, or without one
;; the character before it. The arrow keys move the insertion point: from the selection's start to the left, and up or
;; down by a line, and from its end to the right.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the character, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEKeyRoutine
    bsr.w BeginTrap
    st [TextRecord::CLICK_KIND + 1,a3]
    Trap ObscureCursor
    move.w [a2],d1
    cmpi.b #BACKSPACE_CHARACTER,d1
    beq Backspace

    ; The arrow keys' characters go down from <DOWN_ARROW_CHARACTER>. D2 is 1 for down, and -1 for up.
    moveq #1,d2
    moveq #DOWN_ARROW_CHARACTER,d0
    sub.b d1,d0
    blt ToCharacter
    beq ByLine
    subq.b #1,d0
    beq IsUp
    subq.b #1,d0
    beq IsRight
    subq.b #1,d0
    beq IsLeft
    ToCharacter:
    bra IsCharacter
    IsUp:
    moveq #-1,d2
    ByLine:
    move.w d2,-[a7]
    move.w [TextRecord::START,a3],d3
    move.w d3,d4
    moveq #TextAction::CARET,d7
    bsr.w DoText

    ; The place at the caret's top left, and a line's height from it.
    move.w [a7]+,d2
    bsr.w GetHeightAt
    muls d1,d2
    move.l [TextRecord::SELECTION,a3],[TextRecord::MOUSE,a3]
    add.w d2,[TextRecord::MOUSE,a3]
    bsr.w FindPlace
    st [TextRecord::CLICK_KIND + 1,a3]
    bra HasPlace
    IsRight:
    move.w [TextRecord::END,a3],d6
    addq.w #1,d6
    bra HasPlace
    IsLeft:
    move.w [TextRecord::START,a3],d6
    beq HasPlace
    subq.w #1,d6
    HasPlace:
    ext.l d6
    move.l d6,-[a7]
    move.l d6,-[a7]
    move.l a4,-[a7]
    Trap TESetSelect
    bsr.w ShowCaret::Show
    bra EndCall
    IsCharacter:
    move.l a2,d6
    addq.w #1,d6
    moveq #1,d5
    moveq #0,d7
    bsr.w ReplaceSelection
    bra EndCall
    Backspace:
    move.w [TextRecord::START,a3],d0
    cmp.w [TextRecord::END,a3],d0
    bne Delete
    tst.w d0
    beq EndCall
    bsr.w HideCaret
    subq.w #1,[TextRecord::START,a3]
    Delete:
    move.l a4,-[a7]
    Trap TEDelete
    EndCall:
    moveq #4 + 2,d0
    bra.w TECalTextRoutine::EndTextCall
.endproc

;; Gives the characters that are to replace the selection the style of its first one, or for an insertion point of the
;; character before it. For a text without styles, this does nothing.
;; In: d5 = how many characters there are, a word, a3 = the <TextRecord>
;; Out: d0-d1 = changed, a0-a1 = changed, a2 = changed
;; Keeps: d2-d7, a3-a7
.proc GiveStyle
    move.w d5,-[a7]
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    bsr.w OrderSelection
    move.w d0,d1
    swap d0
    cmp.w d0,d1
    beq HasRun

    ; The first character's run stays, for the new ones.
    subq.w #1,d5
    addq.w #1,d0
    bsr.w RemoveRuns
    HasRun:
    tst.w d5
    beq Done
    subq.w #1,d0
    bsr.w FindRun
    bsr.w MoveRuns
    Done:
    move.w [a7]+,d5
    rts
.endproc

;; Gets the height of the line that a place is in.
;; In: d3 = the place, a word, a3 = the <TextRecord>
;; Out: d1 = the height, d0 = the line's number, words, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc GetHeightAt
    move.l a2,-[a7]
    lea [TextRecord::LINE_STARTS,a3],a2
    move.w d3,d0
    bsr.w SkipLines
    bsr.w GetLineNumber
    bsr.w GetHeightOfLine
    movea.l [a7]+,a2
    rts
.endproc

;; Sets where a text's lines are put: the TESetJust trap. Nothing is drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = a word as <TextRecord::JUSTIFICATION>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetJust
    bsr.w BeginTrap
    move.w [a2],[TextRecord::JUSTIFICATION,a3]
    bra TEKeyRoutine::EndCall
.endproc

;; Draws the lines that a rectangle touches, with the selection.
;; In: a0 = the rectangle, a3 = the <TextRecord>
;; Out: d3-d4 = changed, d7 = changed
.proc DrawLinesIn
    moveq #0,d3
    moveq #-1,d4
    bsr.w LimitToView::LimitToBox
    moveq #TextAction::DRAW,d7
    bsr.w DoText
    bsr.w InvertSelection
    tst.b [TextRecord::CARET_STATE,a3]
    beq MoveText::Done
    bra.w ShowCaret::Invert
.endproc

;; Moves a text in its view: the TEScroll trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how far down, a word, 10(a7) = how far to the right, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEScrollRoutine
    bsr.w BeginTrap
    bsr.w HideCaret
    move.l [a2]+,d3
    bsr MoveText
    EndCall:
    moveq #4 + 2 + 2,d0
    bra.w TECalTextRoutine::EndTextCall
.endproc

;; Moves a text in its view, and draws what comes in.
;; In: d3 = how far down, and in the low word how far to the right, a3 = the <TextRecord>
;; Out: a2 = changed, d3-d4 = changed, d7 = changed
.proc MoveText
    tst.l d3
    beq Done
    pea [a3]
    move.l d3,-[a7]
    Trap OffsetRect
    subq.w #4,a7
    Trap NewRgn
    movea.l [a7]+,a2
    pea [TextRecord::VIEW,a3]
    move.l d3,-[a7]
    move.l a2,-[a7]
    Trap ScrollRect
    bsr.w LetCaretBlink
    move.l a2,-[a7]
    Trap SetClip
    movea.l [a2],a0
    lea [Region::BOX,a0],a0
    bsr DrawLinesIn
    move.l a2,-[a7]
    Trap DisposRgn
    Done:
    rts
.endproc

;; Has <TEIdleRoutine> show the caret, if the text is active and the selection is an insertion point.
;; In: a3 = the <TextRecord>
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc LetCaretBlink
    tst.b [TextRecord::ACTIVE,a3]
    beq.w Done
    move.w [TextRecord::START,a3],d0
    cmp.w [TextRecord::END,a3],d0
    bne Done
    st [TextRecord::CARET_STATE + 1,a3]
    Done:
    rts
.endproc

;; Moves a text in its view, but no further than its ends: the TEPinScroll trap. Up and to the left it goes wrong: the
;; distance that is too much is added instead of taken off.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how far down, a word, 10(a7) = how far to the right, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEPinScroll
    bsr.w BeginTrap
    bsr.w HideCaret
    move.w [a2],d0
    bpl Down

    ; Up: no more than the text goes on under the view. A return at its end makes one more line.
    move.w [TextRecord::LINES,a3],d1
    move.w [TextRecord::LENGTH,a3],d0
    tst.w d0
    beq HasLines
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[-1,a0,d0.w]
    bne HasLines
    addq.w #1,d1
    HasLines:
    moveq #0,d0
    bsr.w GetHeightOfLines
    move.w d0,d1
    move.w [a2],d0
    add.w [a3],d1
    sub.w [TextRecord::VIEW + Rectangle::BOTTOM,a3],d1
    ble TakeOff
    add.w d1,d0
    bpl Across
    add.w d0,[a2]
    bra Across

    ; Down: no more than what is over it.
    Down:
    move.w [a3],d1
    sub.w [TextRecord::VIEW,a3],d1
    bpl TakeOff
    add.w d1,d0
    bmi Across
    TakeOff:
    sub.w d0,[a2]

    ; The same from side to side.
    Across:
    move.w [2,a2],d0
    bpl ToRight
    move.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],d1
    sub.w [TextRecord::VIEW + Rectangle::RIGHT,a3],d1
    ble TakeOffAcross
    add.w d1,d0
    bpl Scroll
    add.w d0,[2,a2]
    bra Scroll
    ToRight:
    move.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],d1
    sub.w [TextRecord::VIEW + Rectangle::LEFT,a3],d1
    bpl TakeOffAcross
    add.w d1,d0
    bmi Scroll
    TakeOffAcross:
    sub.w d0,[2,a2]
    Scroll:
    move.l [a2]+,d3
    bsr.w MoveText
    bsr.w LetCaretBlink
    bra.w TEScrollRoutine::EndCall
.endproc

;; Moves a text so that its selection can be seen, if it follows the caret (<SCROLLS_BIT>): the TESelView trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TESelView
    bsr.w BeginTrap
    bsr ShowSelection
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Moves a text so that the start of its selection can be seen, if it follows the caret.
;; In: a3 = the <TextRecord>, a4 = its handle
;; Out: d3-d4 = changed, d7 = changed, a2 = changed
.proc ShowSelection
    btst #SCROLLS_BIT,[TextRecord::RECALCULATE,a3]
    beq Done
    bsr.w OrderSelection
    move.w [TextRecord::START,a3],d3
    move.w d3,d4
    moveq #TextAction::CARET,d7
    bsr.w DoText
    move.l [TextRecord::SELECTION,a3],d7

    ; The view, less a line's height at the bottom and 1 at the right, has to have the caret's top left.
    lea [Scratch8 + 8].w,a2
    lea [TextRecord::SELECTION,a3],a0
    move.l -[a0],-[a2]
    move.l -[a0],-[a2]
    move.w [TextRecord::START,a3],d3
    bsr.w GetHeightAt
    sub.w d1,[Rectangle::BOTTOM,a2]
    subq.w #1,[Rectangle::RIGHT,a2]
    subq.w #2,a7
    move.l d7,-[a7]
    move.l a2,-[a7]
    Trap PtInRect
    tst.b [a7]+
    bne Done

    ; If not, that goes to the view's bottom right: how far is the one less the other.
    move.l [a2]+,-[a7]
    move.l [a2],-[a7]
    move.l -[a2],-[a7]
    pea [4,a7]
    Trap SubPt
    pea [4,a7]
    Trap AddPt
    move.l d7,-[a7]
    pea [4,a7]
    Trap SubPt
    move.l a4,-[a7]
    Trap TEPinScroll
    Done:
    rts
.endproc

;; Sets if a text follows the caret, and the mouse while it selects: the TEAutoView trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = whether it does, a Boolean in the high byte of a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEAutoViewRoutine
    bsr.w BeginTrap
    tst.b [a2]+
    beq No
    bset #SCROLLS_BIT,[TextRecord::RECALCULATE,a3]
    bra EndCall
    No:
    bclr #SCROLLS_BIT,[TextRecord::RECALCULATE,a3]
    EndCall:
    bra.w TEKeyRoutine::EndCall
.endproc

;; Moves a text that follows the caret by a line, if the mouse is over or under its view, or beside it: what
;; <TextRecord::CLICK_LOOP> has at first.
;; In: a3 = the <TextRecord>, a6 = <EditCall>'s frame of <TEClickRoutine>
;; Out: zero = clear, for going on
;; Keeps: d0-d7, a0-a7
.proc ScrollWithMouse
    movem.l d0-d7/a0-a4,-[a7]
    btst #SCROLLS_BIT,[TextRecord::RECALCULATE,a3]
    beq GoOn
    lea [TextRecord::SELECTION,a3],a0
    lea [Scratch8 + 8].w,a2
    move.l -[a0],-[a2]
    move.l -[a0],-[a2]
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.w [a7]+,d6
    move.w [a7]+,d7

    ; D1 is a line's height: that of the line at the mouse, or of the one at the destination's bottom if the mouse is
    ; under that.
    moveq #0,d4
    move.w [TextRecord::LINE_HEIGHT,a3],d1
    bpl HasHeight
    move.w d6,d0
    cmp.w [TextRecord::DESTINATION + Rectangle::BOTTOM,a3],d0
    ble HasPlace
    move.w [TextRecord::DESTINATION + Rectangle::BOTTOM,a3],d0
    HasPlace:
    bsr.w FindLine
    bge GoOn
    bsr.w GetHeightOfLine
    HasHeight:
    cmp.w [a2]+,d6
    blt Down
    cmp.w [a2]+,d7
    blt ToRight
    cmp.w [a2]+,d6
    bgt Up
    cmp.w [a2]+,d7
    bgt ToLeft
    GoOn:
    moveq #1,d0
    movem.l [a7]+,d0-d7/a0-a4
    rts
    Up:
    neg.w d1
    Down:
    bra Scroll
    ToLeft:
    neg.w d1
    ToRight:
    exg d4,d1
    Scroll:
    move.w d4,-[a7]
    move.w d1,-[a7]
    move.l [EditCall::RECORD,a6],-[a7]
    Trap TEPinScroll
    bra GoOn
.endproc
