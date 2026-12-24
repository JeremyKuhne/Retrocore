; retrocore: style=strict
;; Macintosh SE ROM: TextEdit, the styles of a text ($41216E-$4125F5)
;;
;; The runs and the table of <TextStyles>, and the calls that change and give styles. *Inside Macintosh*, Volume V
;; (INSIDEMAC5), lists the calls.

;; Finds the run that a place is in.
;; In: d0 = the place, a word, a3 = the <TextRecord>
;; Out: a0 = its <StyleRun>, d0 = its number, a word
;; Keeps: d1-d7, a1-a7
.proc FindRun
    movem.l d1-d4,-[a7]

    ; Halves the part from D0 to D1 until it has the first run that starts after the place. The one before it is it.
    addq.w #1,d0
    move.w d0,d2
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    move.w [a0],d1
    lea [TextStyles::STARTS,a0],a0
    moveq #0,d0
    Halve:
    cmp.w d0,d1
    beq Found
    move.w d1,d3
    add.w d0,d3
    lsr.w #1,d3
    moveq #0,d4
    move.w d3,d4
    lsl.l #2,d4 ; times <StyleRun::BYTES>
    cmp.w [0,a0,d4.w],d2
    beq HasNumber
    bls IsBefore
    move.w d3,d0
    addq.w #1,d0
    bra Halve
    IsBefore:
    move.w d3,d1
    bra Halve
    HasNumber:
    move.w d3,d0
    Found:
    tst.w d0
    beq Done
    subq.w #1,d0
    Done:
    moveq #0,d1
    move.w d0,d1
    lsl.l #2,d1 ; times <StyleRun::BYTES>
    adda.l d1,a0
    movem.l [a7]+,d1-d4
    rts
.endproc

;; Counts the runs from one on up to a place.
;; In: a0 = the first one's <StyleRun>, d1 = the place, a word, a3 = the <TextRecord>
;; Out: d0 = how many start before the place, 1 at the least, a word, a1 = changed
;; Keeps: d1-d7, a0, a2-a7
.proc CountRuns
    move.l a0,-[a7]
    movea.l [StyledText::STYLES,a3],a1
    movea.l [a1],a1
    moveq #0,d0
    move.w [a1],d0
    lea [TextStyles::STARTS,a1],a1
    lsl.l #2,d0 ; times <StyleRun::BYTES>
    adda.l d0,a1
    moveq #0,d0
    NextRun:
    addq.l #StyleRun::BYTES,a0
    addq.w #1,d0
    cmpa.l a0,a1
    beq Done
    cmp.w [a0],d1
    bhi NextRun
    Done:
    movea.l [a7]+,a0
    rts
.endproc

;; Gets a style of a text's table.
;; In: d0 = its number, a word, a3 = the <TextRecord>
;; Out: a0 = its <StyleEntry>, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc GetStyle
    mulu #STYLE_ENTRY_BYTES,d0
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::TABLE,a0],a0
    movea.l [a0],a0
    adda.l d0,a0
    rts
.endproc

;; Moves the starts of all runs after one, and the end of the last one.
;; In: a0 = the <StyleRun> before them, d0 = its number, d5 = by how many characters, words, a3 = the <TextRecord>
;; Out: d1 = changed, a0-a1 = changed
;; Keeps: d0, d2-d7, a2-a7
.proc MoveRuns
    movea.l [StyledText::STYLES,a3],a1
    movea.l [a1],a1
    move.w [a1],d1
    sub.w d0,d1
    bls Done
    NextRun:
    addq.l #StyleRun::BYTES,a0
    add.w d5,[a0]
    subq.w #1,d1
    bne NextRun
    Done:
    rts
.endproc

;; Changes the selection's style: the call <StyleCall::SET>. For just an insertion point, or a text without styles, this
;; does nothing, though *Inside Macintosh* has it keep the style for what is typed next.
;; In: a2 = the address of the call's parameters before the handle: whether to draw it, a Boolean in the high byte of a
;;   word, the <TextLook>'s address, a long, and what to change, <StyleChange>'s bits in a word: with more than
;;   <StyleChange::ADD_SIZE> alone or the others together, this does nothing; a3 = the <TextRecord>, a6 = <EditCall>'s
;;   frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TESetStyle
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.w [a2]+,d0
    andi.w #$FF00,d0
    bne Draw
    bsr SetStyle
    bra Done
    Draw:
    move.l a2,-[a7]
    bsr.w HideCaret
    bsr.w InvertSelection
    movea.l [a7]+,a2
    bsr SetStyle
    moveq #0,d7
    bsr.w DrawChange
    bsr.w ShowCaret
    bsr.w InvertSelection
    bsr.w ShowSelection
    Done:
    moveq #2 + 4 + 2 + 4 + 2,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Does the work of <TESetStyle>, without drawing.
;; In: a2 = the address of the call's last two parameters, a3 = the <TextRecord>
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc SetStyle
    movem.l d2-d7/a2/a4/a6,-[a7]
    movea.l [a2]+,a4
    move.w [a2]+,d7
    suba.l a6,a6
    cmpi.w #1 << StyleChange::ADD_SIZE,d7
    bhi Done
    bsr ChangeStyles
    Done:
    movem.l [a7]+,d2-d7/a2/a4/a6
    rts
.endproc

;; Changes the styles of the selection's runs. A run of which only a part is selected is split.
;;
;; <StyleChange::ADD_SIZE> takes the number $0987 for a size of 0, and not the byte that is there, <DefaultFontSize>: a
;; mistake.
;; In: a4 = the <TextLook> to take, a6 = the one that a run must have, or 0 for any, d7 = what to change,
;;   <StyleChange>'s bits in a word, a3 = the <TextRecord>
;; Out: d0-d7 = changed, a0-a2 = changed, a4 = changed
.proc ChangeStyles
    tst.w d7
    beq.w Done
    bsr.w OrderSelection
    move.w d0,d5
    move.w d0,d4
    swap d0
    move.w d0,d3
    sub.w d3,d5
    beq.w Done
    suba.w #STYLE_ENTRY_BYTES,a7
    movea.l a7,a2
    move.w d3,d0
    bsr.w FindRun
    move.w d4,d1
    bsr.w CountRuns
    move.w d0,d2

    ; D3 is the selection's start and end, D4 the new style and font, D5 the size, D6 red and green, and D7 blue and
    ; what to change. A4 is a <StyleEntry> on the stack, A2 the run, and D2 how many there still are.
    swap d3
    move.w d4,d3
    move.w [TextLook::STYLE,a4],d4
    swap d4
    move.w [a4],d4
    move.w [TextLook::SIZE,a4],d5
    move.l [TextLook::COLOR,a4],d6
    swap d7
    move.w [TextLook::COLOR + 4,a4],d7
    swap d7
    movea.l a2,a4
    movea.l a0,a2
    movea.l [StyledText::STYLES,a3],a0
    Trap HLock
    NextRun:
    move.w [StyleRun::STYLE,a2],d0
    bsr.w GetStyle
    bsr.w HasLook
    tst.w d0
    beq.w CountRun
    moveq #STYLE_ENTRY_BYTES,d0
    movea.l a4,a1
    Trap BlockMove

    ; The part before the selection stays, and so does the part after it.
    movea.l a2,a0
    move.l d3,d0
    swap d0
    cmp.w [a2],d0
    bls StartSplit
    bsr.w SplitRun
    addq.w #StyleRun::BYTES,a0
    movea.l a0,a2
    StartSplit:
    cmpi.w #1,d2
    bne EndSplit
    addq.w #StyleRun::BYTES,a0
    cmp.w [a0],d3
    beq EndSplit
    move.w d3,d0
    movea.l a2,a0
    bsr.w SplitRun
    movea.l a0,a2
    EndSplit:
    moveq #1,d0
    movea.l a2,a0
    bsr.w ReleaseStyles
    btst #StyleChange::FONT,d7
    beq FontDone
    move.w d4,[StyleEntry::FONT,a4]
    FontDone:
    btst #StyleChange::STYLE,d7
    beq StyleDone

    ; <TESetStyle> adds bits to a style, or for plain text clears all, and <TEReplaceStyle> sets the style.
    move.l d4,d0
    swap d0
    cmpa.w #0,a6
    beq AddBits
    move.w d0,[StyleEntry::STYLE,a4]
    bra StyleDone
    AddBits:
    tst.w d0
    bne HasBits
    clr.w [StyleEntry::STYLE,a4]
    HasBits:
    or.w d0,[StyleEntry::STYLE,a4]
    StyleDone:
    btst #StyleChange::SIZE,d7
    beq SizeDone
    btst #StyleChange::ADD_SIZE,d7
    bne SizeDone
    move.w d5,[StyleEntry::SIZE,a4]
    SizeDone:
    btst #StyleChange::COLOR,d7
    beq ColorDone
    move.l d6,[StyleEntry::COLOR,a4]
    swap d7
    move.w d7,[StyleEntry::COLOR + 4,a4]
    swap d7
    ColorDone:
    btst #StyleChange::ADD_SIZE,d7
    beq Changed
    move.w [StyleEntry::SIZE,a4],d0
    bne AddSize
    move.w #DefaultFontSize,[StyleEntry::SIZE,a4]
    AddSize:
    add.w d5,[StyleEntry::SIZE,a4]
    Changed:

    ; The style's number, of an old one or a new one.
    movea.l a4,a0
    bsr.w FindStyle
    tst.l d0
    bne HasNumber
    movea.l a4,a0
    bsr.w MeasureStyle
    move.w #1,[a0] ; <StyleEntry::COUNT>
    bsr.w AddStyle
    HasNumber:
    move.w d0,[StyleRun::STYLE,a2]
    CountRun:
    addq.w #StyleRun::BYTES,a2
    subq.w #1,d2
    bne.w NextRun
    movea.l [StyledText::STYLES,a3],a0
    Trap HUnlock
    bsr.w JoinRuns
    adda.w #STYLE_ENTRY_BYTES,a7
    Done:
    rts
.endproc

;; Finds how high a line is in a style.
;; In: a0 = the <StyleEntry>, a3 = the <TextRecord>
;; Out: StyleEntry::HEIGHT = the line's height, StyleEntry::ASCENT = the ascent, d0-d1 = changed, a1 = changed; the port
;;   has the font, the style and the size
;; Keeps: d2-d7, a0, a2-a7
.proc MeasureStyle
    move.l d2,-[a7]
    movea.l [TextRecord::PORT,a3],a1
    move.w [StyleEntry::FONT,a0],[DrawingPort::FONT,a1]
    move.w [StyleEntry::STYLE,a0],[DrawingPort::STYLE,a1]
    move.w [StyleEntry::SIZE,a0],[DrawingPort::TEXT_SIZE,a1]
    bsr.w MeasureFont
    move.w d0,[StyleEntry::ASCENT,a0]
    move.w d1,[StyleEntry::HEIGHT,a0]
    move.l [a7]+,d2
    rts
.endproc

;; Gets the style at a place in the text: the call <StyleCall::GET>. For a text without styles, it is the text's own.
;; In: a2 = the address of the call's parameters before the handle: where the ascent goes, a word, where the line height
;;   goes, a word, where the <TextLook> goes, all addresses, and the place, a word; a3 = the <TextRecord>, a6 =
;;   <EditCall>'s frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TEGetStyle
    tst.w [TextRecord::SIZE,a3]
    bpl NoStyles

    ; The three addresses come off again the other way round: the <TextLook>, the height, and the ascent.
    move.l [a2]+,-[a7]
    move.l [a2]+,-[a7]
    move.l [a2]+,-[a7]
    move.w [a2],d0
    bsr.w FindRun
    move.w [StyleRun::STYLE,a0],d0
    bsr.w GetStyle
    movea.l [a7]+,a1
    move.w [StyleEntry::FONT,a0],[a1]+
    move.w [StyleEntry::STYLE,a0],[a1]+
    move.w [StyleEntry::SIZE,a0],[a1]+
    movea.l a0,a2
    lea [StyleEntry::COLOR,a0],a0
    move.w [a0]+,[a1]+
    move.w [a0]+,[a1]+
    move.w [a0],[a1]
    movea.l [a7]+,a1
    move.w [StyleEntry::HEIGHT,a2],[a1]
    movea.l [a7]+,a1
    move.w [StyleEntry::ASCENT,a2],[a1]
    bra Done
    NoStyles:
    bsr.w MeasureFont
    movea.l [a2]+,a0
    move.w d0,[a0]
    movea.l [a2]+,a0
    move.w d1,[a0]
    movea.l [a2],a0
    movea.l [TextRecord::PORT,a3],a1
    move.w [DrawingPort::FONT,a1],[a0]+
    move.w [DrawingPort::STYLE,a1],[a0]+
    move.w [DrawingPort::TEXT_SIZE,a1],[a0]+
    pea [a0]
    bsr.w GetTextColor
    Done:
    moveq #2 + 4 + 4 + 4 + 4 + 2,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Gives the text's port the style of a run.
;; In: a0 = the <StyleRun>, a3 = the <TextRecord>
;; Out: d0-d1 = changed, a1 = changed
;; Keeps: d2-d7, a0, a2-a7
.proc UseRunStyle
    move.l a0,-[a7]
    move.w [StyleRun::STYLE,a0],d0
    bsr.w GetStyle
    movea.l [TextRecord::PORT,a3],a1
    move.w [StyleEntry::FONT,a0],[DrawingPort::FONT,a1]
    move.w [StyleEntry::STYLE,a0],[DrawingPort::STYLE,a1]
    move.w [StyleEntry::SIZE,a0],[DrawingPort::TEXT_SIZE,a1]
    pea [StyleEntry::COLOR,a0]
    bsr.w SetTextColor
    movea.l [a7]+,a0
    rts
.endproc

;; Makes one run of neighbouring ones that have the same style.
;; In: a3 = the <TextRecord>
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc JoinRuns
    movem.l d2/a2,-[a7]
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    movea.l [TextStyles::TABLE,a0],a2
    movea.l [a2],a2
    move.w [a0],d0
    addq.w #1,d0
    lea [TextStyles::STARTS,a0],a0

    ; A0 is the last run that stays, with the style D1, and A1 the one that is looked at. D2 is how many joined it.
    movea.l a0,a1
    moveq #0,d2
    move.w [StyleRun::STYLE,a0],d1
    NextRun:
    subq.w #1,d0
    beq Done
    addq.w #1,d2
    addq.l #StyleRun::BYTES,a1
    cmp.w [StyleRun::STYLE,a1],d1
    beq NextRun
    subq.w #1,d2
    beq CopyRun
    mulu #STYLE_ENTRY_BYTES,d1
    sub.w d2,[0,a2,d1.l]
    moveq #0,d2
    CopyRun:
    addq.l #StyleRun::BYTES,a0
    move.l [a1],[a0]
    move.w [StyleRun::STYLE,a0],d1
    bra NextRun
    Done:
    suba.l a0,a1
    move.l a1,d0
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a1
    asr.l #2,d0 ; by <StyleRun::BYTES>: how many runs fewer there are
    sub.w d0,[a1]
    movem.l [a7]+,d2/a2
    rts
.endproc

;; Finds if a style is the one that <TEReplaceStyle> is to replace.
;; In: a0 = its <StyleEntry>, a6 = the <TextLook> to look for, or 0 for any, d7 = what to compare, <StyleChange>'s bits
;;   in a word
;; Out: d0 = 1 if it is, and else 0, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc HasLook
    moveq #1,d0
    cmpa.w #0,a6
    beq Done
    btst #StyleChange::FONT,d7
    beq FontSame
    move.w [a6],d1
    cmp.w [StyleEntry::FONT,a0],d1
    bne No
    FontSame:
    btst #StyleChange::STYLE,d7
    beq StyleSame
    move.w [TextLook::STYLE,a6],d1
    cmp.w [StyleEntry::STYLE,a0],d1
    bne No
    StyleSame:
    btst #StyleChange::SIZE,d7
    beq SizeSame
    move.w [TextLook::SIZE,a6],d1
    cmp.w [StyleEntry::SIZE,a0],d1
    bne No
    SizeSame:
    btst #StyleChange::COLOR,d7
    beq Done
    move.l [TextLook::COLOR,a6],d1
    cmp.l [StyleEntry::COLOR,a0],d1
    bne No
    move.w [TextLook::COLOR + 4,a6],d1
    cmp.w [StyleEntry::COLOR + 4,a0],d1
    beq Done
    No:
    moveq #0,d0
    Done:
    rts
.endproc

;; Changes the style of those parts of the selection that have a given one: the call <StyleCall::REPLACE>. For just an
;; insertion point, or a text without styles, this does nothing.
;; In: a2 = the address of the call's parameters before the handle: whether to draw it, a Boolean in the high byte of a
;;   word, the address of the new <TextLook> and of the one to look for, longs, and what to compare and to change,
;;   <StyleChange>'s bits in a word, less than 1 << <StyleChange::ADD_SIZE>; a3 = the <TextRecord>, a6 = <EditCall>'s
;;   frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TEReplaceStyle
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.w [a2]+,d0
    andi.w #$FF00,d0
    bne Draw
    bsr ReplaceStyle
    bra Done
    Draw:
    move.l a2,-[a7]
    bsr.w HideCaret
    bsr.w InvertSelection
    movea.l [a7]+,a2
    bsr ReplaceStyle
    moveq #0,d7
    bsr.w DrawChange
    bsr.w ShowCaret
    bsr.w InvertSelection
    bsr.w ShowSelection
    Done:
    moveq #2 + 4 + 2 + 4 + 4 + 2,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Does the work of <TEReplaceStyle>, without drawing.
;; In: a2 = the address of the call's last three parameters, a3 = the <TextRecord>
;; Out: d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc ReplaceStyle
    movem.l d2-d7/a2/a4/a6,-[a7]
    movea.l [a2]+,a4
    movea.l [a2]+,a6
    move.w [a2]+,d7
    cmpi.w #1 << StyleChange::ADD_SIZE,d7
    bcc Done
    bsr.w ChangeStyles
    Done:
    movem.l [a7]+,d2-d7/a2/a4/a6
    rts
.endproc

;; Finds the place in a text that a point is at: the TEGetOffset trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the point, in the port's coordinates
;; Out: a7 = without the parameters, (a7) = the place, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TEGetOffset
    bsr.w BeginTrap
    move.l [TextRecord::MOUSE,a3],-[a7]
    move.l [a2]+,[TextRecord::MOUSE,a3]
    bsr.w FindPlace
    move.w d6,[a2]
    move.l [a7]+,[TextRecord::MOUSE,a3]
    bra.w TEScrollRoutine::EndCall
.endproc

;; Gets the handle of a text's styles: the call <StyleCall::GET_HANDLE>. It isn't a copy.
;; In: a2 = the address of the call's parameters before the handle: none, but the room for the result, a long. It gets a
;;   handle to the <TextStyles>, or 0 for a text without styles; a3 = the <TextRecord>, a6 = <EditCall>'s frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TEGetStyleHandle
    clr.l [a2]
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.l [StyledText::STYLES,a3],[a2]
    Done:
    moveq #2 + 4,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Gives a text other styles: the call <StyleCall::SET_HANDLE>. For a text without styles, this does nothing.
;; In: a2 = the address of the call's parameters before the handle: a handle to the <TextStyles>; a3 = the <TextRecord>,
;;   a6 = <EditCall>'s frame
;; Out: a7 = the caller's, without the parameters: this ends the call
.proc TESetStyleHandle
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    move.l [a2],[StyledText::STYLES,a3]
    Done:
    moveq #2 + 4 + 4,d0
    bra.w TECalTextRoutine::EndStyleCall
.endproc

;; Sets the port's color for drawing to one of QuickDraw's eight.
;; In: 4(a7) = the address of the color: red, green and blue, words, of which the high bits count, a5 = where the
;;   address of <QuickDrawGlobals> is
;; Out: a7 = without the parameter
;; Keeps: d2-d7, a2-a6
.proc SetTextColor
    movea.l [4,a7],a1
    moveq #0,d1
    move.w [a1]+,d1
    lsl.l #1,d1
    move.w [a1]+,d1
    lsl.l #1,d1
    move.w [a1]+,d1
    lsl.l #1,d1
    swap d1
    lea [Colors,pc],a0
    moveq #0,d0
    lsl.w #1,d1
    move.w [0,a0,d1.w],d0
    movea.l [a5],a0
    movea.l [a0],a0
    move.l d0,[DrawingPort::FORE_COLOR,a0]
    movea.l [a7]+,a0
    addq.w #4,a7
    jmp [a0]

    ;; QuickDraw's colors by the high bits of red, green and blue: black, blue, green, cyan, red, magenta, yellow and
    ;; white.
    Colors:
    .dbyt 33, 409, 341, 273, 205, 137, 69, 30
.endproc

;; Gets the port's color for drawing as red, green and blue.
;; In: 4(a7) = where they go: words, each $FFFF or 0, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = without the parameter
;; Keeps: d2-d7, a2-a6
.proc GetTextColor
    movea.l [4,a7],a1
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::FORE_COLOR,a0],d0

    ; QuickDraw's number has bits for the inks that print a color: cyan, magenta and yellow, 8 to 6, and black, 5, which
    ; is all three. Cyan takes red away, magenta green, and yellow blue.
    btst #5,d0
    beq HasPlanes
    ori.w #$01C0,d0
    HasPlanes:
    lsr.w #1,d0
    moveq #2,d1
    NextColor:
    clr.w [a1]
    lsl.b #1,d0
    bcs SetColor
    not.w [a1]
    SetColor:
    addq.w #2,a1
    dbf d1,NextColor
    movea.l [a7]+,a0
    addq.w #4,a7
    jmp [a0]
.endproc
