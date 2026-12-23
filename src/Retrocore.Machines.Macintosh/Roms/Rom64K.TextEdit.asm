; retrocore: style=strict
;; Macintosh 64K ROM: TextEdit, the editing of short texts ($40F390-$40FCE1)
;;
;; A <TextRecord> has the text, the rectangles that it is laid out and seen in, the selection, and the place where each
;; line starts. <BeginTextCall> and <TECalTextRoutine::EndTextCall> are around nearly every call: they lock the record
;; and the text, and set the port up.
;;
;; <DoText> draws the lines, inverts the selection, and finds the caret and the place of a click, and <FindLines> breaks
;; the text into lines. Both can be replaced (<TEDoText>, <TERecal>), as can what ends a word
;; (<TextRecord::WORD_BREAK>).
;;
;; *Inside Macintosh*, Volume I (INSIDEMAC1), describes the calls.

;; What <DoText> does.
.enum TextAction
    ;; Finds the place's line and where the caret is in it.
    CARET = -2
    ;; Draws.
    DRAW = -1
    ;; Finds the place that <TextRecord::MOUSE> is at.
    FIND = 0
    ;; Inverts, as for a selection.
    INVERT = 1
.endenum

;; What nearly all calls have on the stack, from A7. <BeginTextCall> puts it there.
.enum EditCall
    ;; A copy of the port's clipping region: its handle.
    CLIP = 0
    ;; The flags of the record's handle: a byte.
    RECORD_FLAGS = 4
    ;; The port that was in use.
    PORT = 6
    ;; D2 to D7 and A2 to A4, and then the return address.
    REGISTERS = 10
    ;; The last of the parameters: the record's handle.
    RECORD = 50
    ;; The one before it.
    PARAMETERS = 54
.endenum

;; What <TEDisposeRoutine> has on the stack after D2 to D7 and A2 to A4 are saved, from A7.
.enum SavedCall
    ;; The record's handle.
    RECORD = 40
.endenum

;; What <TextBoxRoutine> has on the stack after D2 to D7 and A2 to A4 are saved, from A7.
.enum TextBoxCall
    ;; As <TextRecord::JUSTIFICATION>: a word.
    JUSTIFICATION = 40
    ;; The rectangle's address.
    BOX = 42
    ;; How many characters: a long.
    LENGTH = 46
    ;; Their address.
    TEXT = 50
.endenum

;; What <TENewRoutine> has on the stack after D2 to D7 and A2 to A4 are saved, from A7.
.enum NewTextCall
    ;; The address of the rectangle that the text is seen in.
    VIEW = 40
    ;; The address of the one that it is laid out in.
    DESTINATION = 44
    ;; The result: the record's handle.
    RESULT = 48
.endenum

;; What <FindLines> has saved registers in, from A6, and gives back changed.
.enum FindLinesFrame
    ;; The low word of D2: the place from which on the text changed.
    FIRST_CHANGED = -22
    ;; The low word of D4: the place up to which it did.
    LAST_CHANGED = -14
.endenum

;; What <GetFontInfo> gives: how far the font goes over and under its base line, its widest character and the space
;; between lines, four words.
FONT_INFO_BYTES = 8

;; What a <TextRecord> has before its lines, and room for four words of those.
NEW_TEXT_BYTES = 104

;; How many lines more <FindLines> makes room for at a time, in bytes.
MORE_LINES_BYTES = 8

;; What <FindLines> takes as the change to find all lines again.
ALL_LINES = $8002

;; The left end of what is drawn for a line's first character, so that it is all of the view.
FAR_LEFT = $8002

;; The right end of what is drawn for its last one.
FAR_RIGHT = $7FFE

;; Where a line's last character seems to end if it is a return.
RETURN_RIGHT = $7000

;; The bottom and the right end of what is erased under the last line.
ERASE_RIGHT = $7FF0

;; What the backspace key gives.
BACKSPACE_CHARACTER = 8

;; Gets the handle of a text's characters: the TEGetText trap. It isn't a copy.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter, (a7) = the characters' handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TEGetText
    bsr.w BeginTextCall
    move.l [TextRecord::TEXT,a3],[a2]
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Sets TextEdit up, with an empty scrap: the TEInit trap.
;; Keeps: d3-d7, a2-a7
.proc TEInit
    moveq #0,d0
    move.w d0,[TEScrpLength].w
    Trap NewHandle
    move.l a0,[TEScrpHandle].w
    lea [DoText::Standard,pc],a0
    move.l a0,[TEDoText].w
    lea [FindLines::Standard,pc],a0
    move.l a0,[TERecal].w
    lea [IsWordEnd,pc],a0
    move.l a0,[WordBreakRoutine].w
    rts
.endproc

;; Frees a text and its characters: the TEDispose trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEDisposeRoutine
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [SavedCall::RECORD,a7],a4
    movea.l [a4],a3
    movea.l [TextRecord::TEXT,a3],a0
    Trap DisposHandle
    movea.l a4,a0
    Trap DisposHandle
    moveq #4,d0
    bra TextBoxRoutine::EndCall
.endproc

;; Draws a text in a rectangle, with a new line wherever one is full: the TextBox trap. It doesn't check that there is
;; room enough in memory.
;; In: 4(a7) = where the lines are put, a word as <TextRecord::JUSTIFICATION>, 6(a7) = the rectangle's address, 10(a7) =
;;   how many characters, a long, 14(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TextBoxRoutine
    movem.l d2-d7/a2-a4,-[a7]
    subq.w #4,a7
    move.l [TextBoxCall::BOX + 4,a7],-[a7]
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    Trap EraseRect
    Trap TENew
    movea.l [a7]+,a4
    movea.l [a4],a0
    move.w [TextBoxCall::JUSTIFICATION,a7],[TextRecord::JUSTIFICATION,a0]
    move.l [TextBoxCall::LENGTH,a7],d0
    beq Drawn
    move.l [TextBoxCall::TEXT,a7],-[a7]
    move.l d0,-[a7]
    move.l a4,-[a7]
    Trap TESetText
    move.l [TextBoxCall::BOX,a7],-[a7]
    move.l a4,-[a7]
    Trap TEUpdate
    Drawn:
    move.l a4,-[a7]
    Trap TEDispose
    moveq #2 + 4 + 4 + 4,d0
    EndCall:
    bra TECalTextRoutine::Leave
.endproc

;; Gives a text a copy of characters: the TESetText trap. The selection is an insertion point after them. Nothing is
;; drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetTextRoutine
    bsr.w BeginTextCall
    move.l [a2]+,d0
    move.w d0,[TextRecord::START,a3]
    move.w d0,[TextRecord::END,a3]
    move.w d0,[TextRecord::LENGTH,a3]
    movea.l [a2]+,a0
    movea.l [TextRecord::TEXT,a3],a1
    bclr #LOCKED_BIT,[a1]
    Trap PtrToXHand
    move.l a4,-[a7]
    Trap TECalText
    EndCall:
    bra.w TEInsert::EndCall
.endproc

;; Breaks all of a text into lines, after a change of its characters, font or rectangle: the TECalText trap. Nothing is
;; drawn.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECalTextRoutine
    bsr.w BeginTextCall

    move.l [TextRecord::START,a3],-[a7]

    ; From the start, but leaves the selection as it is.
    clr.w [TextRecord::START,a3]
    move.w #ALL_LINES,d7
    clr.l [TextRecord::LINE_STARTS,a3]
    bsr.w FindLines
    move.l [a7]+,[TextRecord::START,a3]

    ;; Ends a call whose only parameter is the record's handle.
    EndWithOne:
    moveq #4,d0

    ;; Ends a call that <BeginTextCall> began, and returns to its caller.
    ;; In: d0 = how many bytes of parameters it has, a word
    EndTextCall:
    movea.l [EditCall::RECORD,a7],a4
    movea.l [a4],a3
    move.w d0,d4
    movea.l [TextRecord::TEXT,a3],a0
    bclr #LOCKED_BIT,[a0]
    move.l [a7],-[a7]
    Trap SetClip
    Trap DisposRgn
    move.b [a7]+,[a4]
    Trap SetPort
    move.w d4,d0

    ;; Ends a call that has only saved the registers.
    Leave:
    movem.l [a7]+,d2-d7/a2-a4
    movea.l [a7]+,a0
    adda.w d0,a7
    jmp [a0]
.endproc

;; Changes the selection: the TESetSelect trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the place where the selection ends, a long, 12(a7) = the place where
;;   it starts, a long
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetSelect
    bsr.w BeginTextCall
    bsr.w HideCaret
    bsr.w InvertSelection

    ; Longs, of which only the low words stay.
    move.l [a2]+,[TextRecord::END - 2,a3]
    move.l [a2]+,[TextRecord::START - 2,a3] ; the end of <TextRecord::MOUSE> gets the high word
    bsr.w BeginTextCall::LimitSelection
    bsr.w ShowCaret
    bsr.w InvertSelection
    bra TESetTextRoutine::EndCall
.endproc

;; Makes a text without characters, in the port that is in use and with its font: the TENew trap.
;; In: 4(a7) = the address of the rectangle that it is seen in, 8(a7) = the address of the one that it is laid out in
;; Out: a7 = without the parameters, (a7) = the <TextRecord>'s handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TENewRoutine
    movem.l d2-d7/a2-a4,-[a7]
    moveq #NEW_TEXT_BYTES,d0
    Trap NewHandle, CLEAR
    movea.l a0,a4
    bset #LOCKED_BIT,[a4]
    movea.l [a4],a3
    moveq #0,d0
    Trap NewHandle
    move.l a0,[TextRecord::TEXT,a3]
    lea [a3],a0
    movea.l [NewTextCall::DESTINATION,a7],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    movea.l [NewTextCall::VIEW,a7],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    subq.w #FONT_INFO_BYTES,a7
    move.l a7,-[a7]
    Trap GetFontInfo

    ; Of what <GetFontInfo> gives, a line's height is all but the widest character.
    move.w [a7]+,d0
    move.w d0,[TextRecord::ASCENT,a3]
    add.w [a7]+,d0
    addq.w #2,a7
    add.w [a7]+,d0
    move.w d0,[TextRecord::LINE_HEIGHT,a3]

    ; Font and style, and then mode and size.
    movea.l [a5],a2
    movea.l [a2],a2
    move.l a2,[TextRecord::PORT,a3]
    move.l [DrawingPort::FONT,a2],[TextRecord::FONT,a3]
    move.l [DrawingPort::TEXT_MODE,a2],[TextRecord::MODE,a3]
    move.l [WordBreakRoutine].w,[TextRecord::WORD_BREAK,a3]
    bclr #LOCKED_BIT,[a4]
    move.l a4,[NewTextCall::RESULT,a7]
    moveq #4 + 4,d0
    bra.w TECalTextRoutine::Leave
.endproc

;; Draws the lines of a text that a rectangle touches: the TEUpdate trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the rectangle's address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEUpdateRoutine
    bsr.w BeginTextCall
    movea.l [a2]+,a0
    move.w [a0],d0
    move.w [Rectangle::BOTTOM,a0],d1
    bsr.w DrawLinesIn
    bra.w TEScrollRoutine::EndCall
.endproc

;; Finds the word at the place of a double click, or for another click just the place.
;; In: d6 = the place, a word, d2 = not 0 for a double click, a byte, a3 = the <TextRecord>
;; Out: d0 = the place where it starts, d1 = the place where it ends, words
.proc FindClickedWord
    move.w d6,d0
    move.w d6,d1
    tst.b d2
    beq Done
    bsr.w FindWord
    Done:
    rts
.endproc

;; Inverts the selection, if the text is active.
;; In: a3 = the <TextRecord>
;; Out: d3-d4 = changed, d7 = changed
.proc InvertSelection
    tst.b [TextRecord::ACTIVE,a3]
    beq FindClickedWord::Done
    movem.w [TextRecord::START,a3],d3-d4
    moveq #TextAction::INVERT,d7
    bra.w DoText
.endproc

;; Handles a press of the mouse's button in a text: the TEClick trap. It selects while the button is held.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = whether to extend the selection, a Boolean in the high byte of a word,
;;   10(a7) = the point, in the port's coordinates
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEClickRoutine
    bsr.w BeginTextCall
    move.l [EditCall::PARAMETERS + 2,a7],[TextRecord::MOUSE,a3]
    bsr.w FindPlace
    bsr.w HideCaret

    ; A second click soon after the last one at the same place selects words. D2 says so.
    subq.w #4,a7
    Trap TickCount
    move.l [a7],d0
    sub.l [TextRecord::CLICK_TICKS,a3],d0
    cmp.l [DoubleTime].w,d0
    sle d2
    cmp.w [TextRecord::CLICK_PLACE,a3],d6
    seq d1
    and.b d1,d2
    move.w d6,[TextRecord::CLICK_PLACE,a3]
    move.l [a7]+,[TextRecord::CLICK_TICKS,a3]
    tst.b [EditCall::PARAMETERS,a7]
    beq NewSelection

    ; To extend, the start stays if the click is after it, and otherwise the end.
    movem.w [TextRecord::START,a3],d0-d1
    cmp.w d6,d0
    bcc EndStays
    movea.w d0,a2
    movea.w d0,a4
    bra Extend
    EndStays:
    movea.w d1,a2
    movea.w d1,a4
    Extend:
    move.w d6,d5
    bra Grow
    NewSelection:
    bsr InvertSelection
    bsr FindClickedWord
    movem.w d0-d1,[TextRecord::START,a3]

    ; The two ends of the first word stay selected: A2 its start and A4 its end.
    movea.w d0,a2
    movea.w d1,a4
    move.w d6,d5
    move.b [TextRecord::CLICK_KIND,a3],[TextRecord::CLICK_KIND + 1,a3]
    bsr.w ShowCaret
    bsr InvertSelection
    NextLook:
    move.l [TextRecord::CLICK_LOOP,a3],d0
    beq CheckButton
    movea.l d0,a0
    jsr [a0]
    beq LetGo
    CheckButton:
    clr.w -[a7]
    Trap WaitMouseUp
    tst.w [a7]+
    beq LetGo
    pea [TextRecord::MOUSE,a3]
    Trap GetMouse
    bsr FindPlace
    cmp.w d6,d5
    beq NextLook
    bsr.w HideCaret
    Grow:
    bsr.w FindClickedWord
    lea [TextRecord::END,a3],a0

    ; Only what changes is inverted, at both ends.
    cmpa.w d6,a4
    bcs AfterEnd
    move.w -[a0],d3
    move.w d0,[a0]+
    move.w d0,d4
    swap d3
    swap d4
    move.w a4,d3
    move.w [a0]+,d4
    move.w a4,-[a0]
    bra InvertBoth
    AfterEnd:
    cmpa.w d6,a2
    bhi Same
    move.w [a0]+,d3
    move.w d1,-[a0]
    move.w d1,d4
    swap d3
    swap d4
    move.w -[a0],d3
    move.w a2,d4
    move.w a2,[a0]+
    InvertBoth:
    moveq #TextAction::INVERT,d7
    bsr.w DoText
    swap d3
    swap d4
    bsr.w DoText
    Same:
    move.w d6,d5
    bra NextLook
    LetGo:
    bsr.w ShowCaret
    moveq #4 + 2 + 4,d0
    bra.w TECalTextRoutine::EndTextCall
.endproc

;; Finds the place in a text that <TextRecord::MOUSE> is at.
;; In: a3 = the <TextRecord>
;; Out: d6 = the place, a word, d3-d4 = changed, d7 = changed
.proc FindPlace
    move.w [TextRecord::MOUSE,a3],d0
    bsr.w FindLine
    bge AtEnd
    add.w d0,d0
    blt AtStart
    movem.w [TextRecord::LINE_STARTS,a3,d0.w],d3-d4
    moveq #TextAction::FIND,d7
    bsr DoText
    move.w d0,d6
    rts
    AtEnd:
    move.w [TextRecord::LENGTH,a3],d6
    rts
    AtStart:
    moveq #0,d6
    rts
.endproc

;; Moves <TextRecord::SELECTION> and the pen down by a line.
;; In: a3 = the <TextRecord>, a2 = the port
;; Out: d0 = changed
.proc MoveLineDown
    move.w [TextRecord::LINE_HEIGHT,a3],d0
    add.w d0,[TextRecord::SELECTION,a3]
    add.w d0,[TextRecord::SELECTION + Rectangle::BOTTOM,a3]
    add.w d0,[DrawingPort::PEN,a2]
    rts
.endproc

;; Moves the pen on from the left of the text's rectangle to where a line starts.
;; In: d6 = the place where the line starts, a word, a4 = the address of the place where it ends, a3 = the <TextRecord>,
;;   a2 = the port
;; Out: d0-d1 = changed, a0-a1 = changed
.proc PlaceLine
    move.w d3,-[a7]
    move.w [a4],d3
    bsr MeasureLine
    move.w [a7]+,d3

    ; What the line leaves free goes before it, or half of that.
    move.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],d1
    sub.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],d1
    sub.w d0,d1
    subq.w #1,d1
    tst.w [TextRecord::JUSTIFICATION,a3]
    beq AtLeft
    bmi AllOfIt
    asr.w #1,d1
    AllOfIt:
    add.w d1,[DrawingPort::PEN + Point::ACROSS,a2]
    AtLeft:
    addq.w #1,[DrawingPort::PEN + Point::ACROSS,a2]
    rts
.endproc

;; Finds how wide characters are, without the spaces and what else ends a word after the last one.
;; In: d6 = the place of the first, d3 = the place after the last, words, a3 = the <TextRecord>
;; Out: d0 = how wide, a word, d1 = changed, a0-a1 = changed
.proc MeasureLine
    move.w d3,-[a7]
    NextSpace:
    subq.w #1,d3
    cmp.w d3,d6
    beq EndKnown
    movea.w d3,a1
    bsr.w CallWordBreak
    bne NextSpace
    EndKnown:
    addq.w #1,d3
    bsr MeasureAll
    move.w [a7]+,d3
    rts
.endproc

;; Finds how wide characters are, with the spaces.
;; In: d6 = the place of the first, d3 = the place after the last, words, a3 = the <TextRecord>
;; Out: d0 = how wide, a word, d1 = changed, a0-a1 = changed
.proc MeasureAll
    subq.w #2,a7
    movea.l [TextRecord::TEXT,a3],a0
    move.l [a0],-[a7]
    move.w d6,-[a7]
    move.w d3,-[a7]
    sub.w d6,[a7]
    Trap TextWidth
    move.w [a7]+,d0
    rts
.endproc

;; Draws, inverts or finds something in a text.
;; In: d7 = the <TextAction>, a word, d3 = the place to start at, d4 = the place to end at, words, both the caret's
;;   place for <TextAction::CARET>, a3 = the <TextRecord>
;; Out: a0 = the port, whose pen is where the last thing ended, d0 = the place that <TextRecord::MOUSE> is at for
;;   <TextAction::FIND>, a word, and else changed, d1 = changed, a1 = changed
;; Keeps: d2-d7, a2-a7
.proc DoText
    move.l [TEDoText].w,-[a7]
    rts

    ;; What <TEDoText> holds.
    Standard:
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [a5],a2
    movea.l [a2],a2

    ; Starts with the text's first line.
    move.w [a3],d0
    move.w d0,[TextRecord::SELECTION,a3]
    add.w [TextRecord::LINE_HEIGHT,a3],d0
    move.w d0,[TextRecord::SELECTION + Rectangle::BOTTOM,a3]
    move.l [a3],[DrawingPort::PEN,a2]
    move.w [TextRecord::ASCENT,a3],d0
    add.w d0,[DrawingPort::PEN,a2]
    cmp.w d3,d4
    bcc InOrder
    exg d4,d3
    InOrder:
    lea [TextRecord::LINE_STARTS,a3],a4

    ; Looks for the line that the start is in: D6 is where a line starts and D0 where the next one does.
    NextLine:
    move.w [a4]+,d6
    move.w [a4],d0
    cmp.w [TextRecord::LENGTH,a3],d0
    bcc LastLine
    cmp.w d0,d3
    bcs LineFound
    bne NotInLine

    ; For the caret, a place where one line ends and the next starts is in the first of them, if
    ; <TextRecord::CLICK_KIND> is 0.
    cmpi.w #TextAction::CARET & $FFFF,d7
    bne NotInLine
    tst.b [TextRecord::CLICK_KIND + 1,a3]
    beq LineFound
    NotInLine:
    bsr.w MoveLineDown
    bra NextLine

    ; After a return at the text's end, the caret is on a line of its own.
    LastLine:
    cmpi.b #TextAction::CARET & $FF,d7
    bne LineFound
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    move.b [-1,a0,d0.w],d1
    cmpi.b #RETURN_CHARACTER,d1
    bne LineFound
    cmp.w d3,d0
    bne LineFound
    bsr.w MoveLineDown
    move.w [a4],d6
    bra StartKnown

    ; What comes before the start in its line moves the pen on.
    LineFound:
    bsr.w MeasureAll
    add.w d0,[DrawingPort::PEN + Point::ACROSS,a2]
    StartKnown:
    bsr.w PlaceLine
    move.w d3,d6
    bra.w CheckEnd

    ; From here on, D6 is the place that is reached.
    NextPart:
    cmp.w [a4],d6
    bcs InLine
    addq.w #2,a4
    move.w [DrawingPort::PEN,a2],d0
    cmp.w [TextRecord::VIEW + Rectangle::BOTTOM,a3],d0
    bgt.w Return ; the rest is under the view
    bsr.w MoveLineDown
    move.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],[DrawingPort::PEN + Point::ACROSS,a2]
    bsr.w PlaceLine

    ; To find a place, a character at a time, and otherwise all up to the line's end or the place to end at.
    InLine:
    move.w [DrawingPort::PEN + Point::ACROSS,a2],[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.w [DrawingPort::PEN + Point::ACROSS,a2],[Scratch8].w
    tst.w d7
    bne UpToEnd
    move.w d6,d3
    addq.w #1,d3
    bra PartKnown
    UpToEnd:
    cmp.w [a4],d4
    bcc UpToLineEnd
    move.w d4,d3
    bra PartKnown
    UpToLineEnd:
    move.w [a4],d3
    PartKnown:
    bsr.w MeasureAll
    move.w d0,d2
    add.w [DrawingPort::PEN + Point::ACROSS,a2],d0
    move.w d0,d5 ; the part's right end
    move.w d0,-[a7]
    move.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]

    ; A line's first character has all that is left of it, and its last one all that is right of it.
    cmp.w [-2,a4],d6
    bne NotFirst
    move.w #FAR_LEFT,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    add.w d5,d5 ; this and the next two leave D5 as it was
    sub.w [Scratch8].w,d5
    sub.w d2,d5
    NotFirst:
    cmp.w [a4],d3
    bne NotLast
    move.w #FAR_RIGHT,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[0,a0,d6.w]
    bne NotLast
    move.w #RETURN_RIGHT,d5 ; so a click is always before a return
    NotLast:
    tst.w d7
    bpl Drawn
    pea [TextRecord::SELECTION,a3]
    Trap EraseRect
    movea.l [TextRecord::TEXT,a3],a0
    move.l [a0],-[a7]
    move.w d6,-[a7]
    move.w d3,-[a7]
    sub.w d6,[a7]
    Trap DrawText
    Drawn:
    move.w d3,d6
    move.w [a7]+,[DrawingPort::PEN + Point::ACROSS,a2]
    tst.w d7
    ble Inverted
    move.l [TextRecord::HILITE_HOOK,a3],d0
    bsr InvertPart
    Inverted:
    tst.w d7
    bne CheckEnd
    clr.w -[a7]
    move.l [TextRecord::MOUSE,a3],-[a7]
    pea [TextRecord::SELECTION,a3]
    Trap PtInRect
    tst.b [a7]+
    beq CheckEnd
    sf [TextRecord::CLICK_KIND,a3]

    ; In the left half of the character, the place is before it.
    sub.w [TextRecord::MOUSE + Point::ACROSS,a3],d5
    sub.w [TextRecord::MOUSE + Point::ACROSS,a3],d5
    add.w [Scratch8].w,d5
    blt Return
    subq.w #1,d6
    st [TextRecord::CLICK_KIND,a3]
    bra Return
    CheckEnd:
    cmp.w d4,d6
    bcc AtEnd
    cmp.w [TextRecord::LENGTH,a3],d6
    bcs.w NextPart
    AtEnd:
    moveq #0,d6
    Return:
    move.w d6,d0
    movea.l a2,a0
    movem.l [a7]+,d2-d7/a2-a4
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

;; Begins a call: saves the registers and what <EditCall> has, locks the record and the characters, and sets the port
;; up.
;; In: (a7) = the return address of this routine, 4(a7) = that of the call itself, 8(a7) = the <TextRecord>'s handle
;; Out: a7 = at an <EditCall>, a4 = the <TextRecord>'s handle, a3 = the <TextRecord>, a2 = the address of the parameters
;;   before the handle, d0 = the place where the selection ends, a word
.proc BeginTextCall
    movea.l [a7]+,a0
    movem.l d2-d7/a2-a4,-[a7]
    suba.w #EditCall::REGISTERS,a7
    move.l a0,-[a7]
    movea.l [EditCall::RECORD + 4,a7],a4
    movea.l [a4],a3
    move.b [a4],[EditCall::RECORD_FLAGS + 4,a7]
    pea [EditCall::PORT + 4,a7]
    Trap GetPort
    bset #LOCKED_BIT,[a4]
    movea.l [TextRecord::PORT,a3],a2
    move.l a2,-[a7]
    Trap SetPort

    ; What is outside the view is clipped, until <TECalTextRoutine::EndTextCall>.
    subq.w #4,a7
    Trap NewRgn
    move.l [a7],[EditCall::CLIP + 4 + 4,a7]
    move.l [a7],-[a7]
    Trap GetClip
    pea [TextRecord::VIEW,a3]
    Trap ClipRect
    move.l [DrawingPort::CLIP,a2],-[a7]
    move.l [a7],-[a7]
    Trap SectRgn
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [TextRecord::FONT,a3],[DrawingPort::FONT,a0]
    move.l [TextRecord::MODE,a3],[DrawingPort::TEXT_MODE,a0]

    ;; Locks the characters, and keeps the selection in the text, and in order.
    LimitSelection:
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    Trap GetHandleSize
    move.w d0,[TextRecord::LENGTH,a3]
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
    lea [EditCall::PARAMETERS + 4,a7],a2
    rts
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

;; Copies the selection to TextEdit's scrap: the TECopy trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECopyRoutine
    bsr.w BeginTextCall
    bsr OrderSelection
    sub.w [a2],d0
    move.w d0,[TEScrpLength].w
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    adda.w [a2],a0
    movea.l [TEScrpHandle].w,a1
    moveq #0,d0
    move.w [TEScrpLength].w,d0
    Trap PtrToXHand
    EndCall:
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Moves the selection to TextEdit's scrap: the TECut trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECut
    bsr.w BeginTextCall
    move.l a4,-[a7]
    move.l a4,-[a7]
    Trap TECopy
    Trap TEDelete
    bra TECopyRoutine::EndCall
.endproc

;; Removes the selection: the TEDelete trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEDeleteRoutine
    bsr.w BeginTextCall
    bsr.w HideCaret
    bsr RemoveSelection
    bsr DrawChange
    bsr.w ShowCaret
    bra TECopyRoutine::EndCall
.endproc

;; Removes the selected characters, without drawing.
;; In: a3 = the <TextRecord>
;; Out: d7 = how many there were, a word, d0-d2 = changed, a0-a2 = changed
.proc RemoveSelection
    bsr OrderSelection
    move.w d0,d7
    sub.w [a2],d7
    beq Done
    subq.l #4,a7
    movea.l [TextRecord::TEXT,a3],a0
    move.l a0,-[a7]
    Trap HUnlock
    move.w [a2],-[a7]
    clr.w -[a7]
    clr.l -[a7]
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

;; Breaks the text into lines again after a change, and draws those that are different.
;; In: d7 = as for <FindLines>, a3 = the <TextRecord>, a4 = its handle, with the selection as <FindLines> wants it
;; Out: a3 = the <TextRecord>, which can have moved, d0-d4 = changed, d7 = changed, a0-a1 = changed
.proc DrawChange
    moveq #0,d2
    move.w [TextRecord::LENGTH,a3],d4
    bsr.w FindLines
    move.w d2,d3
    move.w [TextRecord::LINES,a3],d0
    mulu [TextRecord::LINE_HEIGHT,a3],d0

    ; Erases what is under the last line.
    lea [TextRecord::SELECTION + Rectangle::BOTTOM,a3],a0
    move.l #ERASE_RIGHT << 16 | ERASE_RIGHT,[a0] ; bottom and right
    move.l [a3],-[a0]
    add.w d0,[a0]
    move.l a0,-[a7]
    Trap EraseRect

    ; Lines at the left are only drawn from before the word that the change is in on.
    tst.w [TextRecord::JUSTIFICATION,a3]
    bne StartKnown
    bsr FindFirstWord
    move.w d0,d3
    beq StartKnown
    subq.w #1,d3
    StartKnown:
    moveq #TextAction::DRAW,d7
    bra.w DoText
.endproc

;; Finds the word around the selection's start. It goes on into <FindWord>.
;; In: a3 = the <TextRecord>
;; Out: d0 = the place where it starts, d1 = the place where it ends, words
;; Keeps: d2-d7, a0, a2-a7
.proc FindFirstWord
    move.w [TextRecord::START,a3],d0
.endproc

;; Finds the word around a place.
;; In: d0 = the place, a word, a3 = the <TextRecord>
;; Out: d0 = the place where it starts, d1 = the place where it ends, words, a1 = changed
;; Keeps: d2-d7, a0, a2-a7
.proc FindWord
    move.w d0,d1
    beq NextCharacter
    NextBack:
    subq.w #1,d0
    bls NextCharacter
    movea.w d0,a1
    bsr CallWordBreak
    beq NextBack
    addq.w #1,d0
    NextCharacter:
    cmp.w [TextRecord::LENGTH,a3],d1
    bcc Done
    movea.w d1,a1
    bsr CallWordBreak
    bne Done
    addq.w #1,d1
    bra NextCharacter
    Done:
    rts
.endproc

;; Asks the text's routine if a character ends a word.
;; In: a1 = the character's place, a word, a3 = the <TextRecord>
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
;; In: a0 = the characters' address, d0 = the character's place, a word
;; Out: zero = clear if it does, d0 = changed
;; Keeps: d1-d7, a0-a7
.proc IsWordEnd
    cmpi.b #' ',[0,a0,d0.w]
    sls d0
    tst.b d0
    rts
.endproc

;; Finds where the line after a line starts, or 0 if not even one character fits.
;; In: d6 = the place where the line starts, a word, a3 = the <TextRecord>
;; Out: d0 = the place where the next one does, a word
;; Keeps: d1-d7, a1-a7
.proc FindLineEnd
    movem.l d1-d7/a1-a2,-[a7]
    movea.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],a2
    suba.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],a2
    subq.w #1,a2
    moveq #-2,d5
    moveq #-1,d7 ; whole words at first
    TryAgain:
    move.w d6,d3

    ; Adds word for word, until the line is too wide, a return, or the end of the text.
    NextWord:
    cmp.w [TextRecord::LENGTH,a3],d3
    bcc AtEnd
    tst.b [TextRecord::RETURN_ONLY,a3]
    bne Fits
    tst.w d7
    beq OneCharacter
    move.w d3,d0
    bsr FindWord
    bra Measure
    OneCharacter:
    move.w d3,d1
    addq.w #1,d1
    Measure:
    move.w d1,d3
    bsr.w MeasureLine
    cmp.w a2,d0
    bge LineFull
    Fits:
    move.w d3,d5
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[0,a0,d3.w]
    beq LineFull
    addq.w #1,d3 ; over the space, or over a character that isn't measured
    bra NextWord
    AtEnd:
    move.w [TextRecord::LENGTH,a3],d5
    subq.w #1,d5

    ; A word that is too wide for a line by itself is cut.
    LineFull:
    moveq #0,d7
    addq.w #1,d5
    bmi TryAgain
    move.w d5,d0
    movem.l [a7]+,d1-d7/a1-a2
    rts
.endproc

;; Breaks a text into lines after a change.
;; In: d7 = how many characters fewer there are, a word, or <ALL_LINES>, a3 = the <TextRecord>, a4 = its handle, with
;;   <TextRecord::START> where the text changed and <TextRecord::END> where the part that was replaced ended, the same
;;   place if characters were only taken out, or the selection's end if they were put in before it. D2 = 0 and D4 = the
;;   text's length, words, for a caller that wants the places back
;; Out: a3 = the <TextRecord>, which can have moved, d2 = the place from which on it has to be drawn, as it was if the
;;   change is in the text's first word, d4 = the place up to which it has, as it was if no later line starts where it
;;   did before, words
;; Keeps: d3, d5-d7, a2, a4-a7
.proc FindLines
    move.l [TERecal].w,-[a7]
    rts

    ;; What <TERecal> holds.
    Standard:
    link a6,#0
    movem.l d2-d6/a2,-[a7]
    lea [TextRecord::LINES,a3],a2
    clr.w [a2]+
    bsr.w FindFirstWord

    ; Finds the line that the word before the change is in. The lines before it stay as they are.
    move.w d0,d3
    beq AtTop
    subq.w #1,d3
    NextOld:
    move.w [a2]+,d6
    move.w d6,[FindLinesFrame::FIRST_CHANGED,a6]
    move.w [a2],d0
    cmp.w [TextRecord::LENGTH,a3],d0
    bcc ChangeInLine
    cmp.w d0,d3
    bcs ChangeInLine
    addq.w #1,[TextRecord::LINES,a3]
    bra NextOld
    AtTop:
    move.w [a2]+,d6
    bra ChangeInLine
    NextLine:
    cmp.w [TextRecord::LENGTH,a3],d6
    bcc Finish
    ChangeInLine:
    bsr.w FindLineEnd
    move.w d0,d3
    cmp.w [TextRecord::END,a3],d3
    bls StoreLine
    sub.w d3,[a2]
    cmp.w [a2],d7
    beq RestIsSame
    StoreLine:
    bsr AddLine
    move.w d3,[a2]+
    move.w d3,d6
    bra NextLine

    ; The line starts where it did before, but for the change, so the rest only moves.
    RestIsSame:
    move.w d3,[FindLinesFrame::LAST_CHANGED,a6]
    add.w d3,[a2]
    MoveNext:
    bsr AddLine
    sub.w d7,[a2]
    move.w [a2]+,d6
    cmp.w [TextRecord::LENGTH,a3],d6
    bcs MoveNext
    Finish:
    bsr AddLine
    move.w d6,-[a2]
    subq.w #1,[TextRecord::LINES,a3]
    tst.w [TextRecord::LENGTH,a3]
    bne HasLines
    clr.w [TextRecord::LINES,a3]
    HasLines:
    movem.l [a7]+,d2-d6/a2
    unlk a6
    rts
.endproc

;; Counts a line, and makes the record longer if there is no room for it.
;; In: a3 = the <TextRecord>, a4 = its handle, a2 = an address in it
;; Out: a3 = the <TextRecord>, a2 = the address in it, which can have moved, d0-d1 = changed, a0 = changed
.proc AddLine
    addq.w #1,[TextRecord::LINES,a3]
    movea.l a4,a0
    Trap GetHandleSize
    move.l d0,d1
    moveq #NEW_TEXT_BYTES,d0
    add.w [TextRecord::LINES,a3],d0
    add.w [TextRecord::LINES,a3],d0
    cmp.l d0,d1
    bge Done
    suba.l a3,a2
    addq.w #MORE_LINES_BYTES,d0
    bclr #LOCKED_BIT,[a4]
    Trap SetHandleSize
    Trap HLock
    movea.l [a4],a3
    adda.l a3,a2
    Done:
    rts
.endproc

;; Draws the caret, if the text is active and the selection is an insertion point.
;; In: a3 = the <TextRecord>
;; Keeps: d1-d7, a2-a7
.proc ShowCaret
    tst.b [TextRecord::ACTIVE,a3]
    beq AddLine::Done
    move.w [TextRecord::START,a3],d0
    cmp.w [TextRecord::END,a3],d0
    bne AddLine::Done
    lea [TextRecord::CARET_STATE + 1,a3],a0
    st [a0]
    tst.b -[a0]
    bne AddLine::Done
    st [a0]
    Invert:
    bra HideCaret::InvertCaret
.endproc

;; Takes the caret away, if it is drawn.
;; In: a3 = the <TextRecord>
;; Keeps: d0-d7, a2-a7
.proc HideCaret
    tst.b [TextRecord::ACTIVE,a3]
    beq AddLine::Done
    lea [TextRecord::CARET_STATE + 1,a3],a0
    sf [a0]
    tst.b -[a0]
    beq AddLine::Done
    sf [a0]

    ;; Inverts the caret.
    InvertCaret:
    movem.l d0-d7,-[a7]
    move.w [TextRecord::START,a3],d3
    move.w d3,d4
    moveq #TextAction::CARET,d7
    bsr.w DoText

    ; It is a pixel wide, left of the character.
    move.w [DrawingPort::PEN + Point::ACROSS,a0],d0
    move.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    subq.w #1,d0
    move.w d0,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    move.l [TextRecord::CARET_HOOK,a3],d0
    bsr.w InvertPart
    movem.l [a7]+,d0-d7
    rts
.endproc

;; Shows the selection of a text, or has <TEIdleRoutine> show the caret: the TEActivate trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEActivateRoutine
    bsr.w BeginTextCall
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
    bsr.w BeginTextCall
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
    bsr.w BeginTextCall
    tst.b [TextRecord::CARET_STATE + 1,a3]
    beq EndCall
    subq.w #4,a7
    Trap TickCount
    movea.l [a7]+,a0
    cmpa.l [TextRecord::CARET_TICKS,a3],a0
    bcs EndCall
    adda.l [CaretTime].w,a0
    move.l a0,[TextRecord::CARET_TICKS,a3]
    bsr.w HideCaret::InvertCaret
    not.b [TextRecord::CARET_STATE,a3]
    EndCall:
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Replaces the selection by TextEdit's scrap: the TEPaste trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEPaste
    bsr.w BeginTextCall
    movea.l [TEScrpHandle].w,a1
    bset #LOCKED_BIT,[a1]
    move.l [a1],d6
    moveq #0,d5
    move.w [TEScrpLength].w,d5
    bsr ReplaceSelection
    movea.l [TEScrpHandle].w,a1
    bclr #LOCKED_BIT,[a1]
    bra TEIdleRoutine::EndCall
.endproc

;; Replaces the selection by other characters, and draws the change.
;; In: d5 = how many characters, a long, d6 = their address, a3 = the <TextRecord>, a4 = its handle
;; Out: a3 = the <TextRecord>, which can have moved, d0-d4 = changed, d7 = changed, a0-a2 = changed
.proc ReplaceSelection
    bsr.w HideCaret
    bsr.w InvertSelection
    bsr.w RemoveSelection
    bsr InsertCharacters
    bsr.w DrawChange
    lea [TextRecord::START,a3],a0
    add.w d5,[a0]
    move.w [a0]+,[a0]
    bsr.w ShowCaret
    rts
.endproc

;; Puts characters in before the selection, without drawing.
;; In: d5 = how many characters, a long, d6 = their address, d7 = how many were taken out there, a word, a3 = the
;;   <TextRecord>
;; Out: d7 = how many characters fewer there are, a word, d0-d2 = changed, a0-a1 = changed
.proc InsertCharacters
    subq.l #4,a7
    movea.l [TextRecord::TEXT,a3],a0
    move.l a0,-[a7]
    Trap HUnlock
    move.w [TextRecord::START,a3],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    Trap Munger
    addq.l #4,a7
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    add.w d5,[TextRecord::LENGTH,a3]
    sub.w d5,d7
    rts
.endproc

;; Puts characters in before the selection: the TEInsert trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEInsert
    bsr.w BeginTextCall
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
;; the character before it.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the character, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEKeyRoutine
    bsr.w BeginTextCall
    st [TextRecord::CLICK_KIND + 1,a3]
    Trap ObscureCursor
    move.w [a2],d1
    cmpi.b #BACKSPACE_CHARACTER,d1
    beq Backspace
    move.l a2,d6
    addq.w #1,d6
    moveq #1,d5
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

;; Moves a text in its view: the TEScroll trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how far down, a word, 10(a7) = how far to the right, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEScrollRoutine
    bsr.w BeginTextCall
    bsr.w HideCaret
    move.l [a2]+,d2
    pea [a3]
    move.l d2,-[a7]
    Trap OffsetRect
    subq.w #4,a7
    Trap NewRgn
    movea.l [a7]+,a2
    pea [TextRecord::VIEW,a3]
    move.l d2,-[a7]
    move.l a2,-[a7]
    Trap ScrollRect
    bsr.w ShowCaret
    move.l a2,-[a7]
    Trap SetClip
    movea.l [a2],a0
    move.w [Region::BOX,a0],d0
    move.w [Region::BOX + Rectangle::BOTTOM,a0],d1
    bsr DrawLinesIn
    move.l a2,-[a7]
    Trap DisposRgn
    EndCall:
    moveq #8,d0
    bra.w TECalTextRoutine::EndTextCall
.endproc

;; Sets where a text's lines are put: the TESetJust trap. Nothing is drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = a word as <TextRecord::JUSTIFICATION>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetJust
    bsr.w BeginTextCall
    move.w [a2],[TextRecord::JUSTIFICATION,a3]
    bra TEKeyRoutine::EndCall
.endproc

;; Finds which line is at a height.
;; In: d0 = the height, in the port's coordinates, a word, a3 = the <TextRecord>
;; Out: d0 = the line's number from 0, a word, and the flags of its comparison with the number of lines
;; Keeps: d1-d7, a0-a7
.proc FindLine
    sub.w [a3],d0
    ext.l d0
    divs [TextRecord::LINE_HEIGHT,a3],d0
    cmp.w [TextRecord::LINES,a3],d0
    Done:
    rts
.endproc

;; Draws the lines that are between two heights, with the selection.
;; In: d0 = the upper height, d1 = the lower one, in the port's coordinates, words, a3 = the <TextRecord>
;; Out: d3-d4 = changed, d7 = changed
.proc DrawLinesIn
    moveq #0,d3
    bsr FindLine
    bge Drawn
    add.w d0,d0
    blt StartKnown
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d3
    StartKnown:
    moveq #-1,d4 ; up to the text's end
    add.w [TextRecord::LINE_HEIGHT,a3],d1
    subq.w #1,d1
    move.w d1,d0
    bsr FindLine
    bge EndKnown
    add.w d0,d0
    move.w [TextRecord::LINE_STARTS,a3,d0.w],d4
    EndKnown:
    moveq #TextAction::DRAW,d7
    bsr.w DoText
    Drawn:
    bsr.w InvertSelection
    tst.b [TextRecord::CARET_STATE,a3]
    beq FindLine::Done
    bra.w ShowCaret::Invert
.endproc
