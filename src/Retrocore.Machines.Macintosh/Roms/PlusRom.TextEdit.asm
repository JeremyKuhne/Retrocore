; retrocore: style=strict
;; Macintosh Plus ROM: TextEdit, the editing of short texts ($41608E-$416DAB)
;;
;; A <TextRecord> has the text, the rectangles that it is laid out and seen in, the selection, and the place where each
;; line starts. <BeginTextCall> and <TECalTextRoutine::EndTextCall> are around nearly every call: they lock the record
;; and the text, and set the port up.
;;
;; <DoText> draws the lines, inverts the selection, and finds the caret and the place of a click, and <FindLines> breaks
;; the text into lines. Both can be replaced (<TEDoText>, <TERecal>), as can what they are made of: <MeasureLine>,
;; <FindWord> and <FindLineEnd>.
;;
;; *Inside Macintosh*, Volumes III and IV (INSIDEMAC3, INSIDEMAC4), list the calls.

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

;; What <FindWord> looks for a word for. While it looks back, <LOOKS_BACK_BIT> is set too.
.enum WordUse
    ;; A double click.
    CLICK = 4
    ;; A selection that grows after a double click.
    DRAG = 8
    ;; The end of a line.
    LINE_END = 12
    ;; The line that a change of the text starts in.
    LINE_START = 16
.endenum

;; Of a <WordUse>, set while <FindWord> looks back from the place. The use is in the high word then.
LOOKS_BACK_BIT = 17

;; The frame of nearly all calls, from A6. <BeginTextCall> makes it.
.enum EditCall
    LOCALS = -12
    ;; The flags of the text's handle: a byte.
    TEXT_FLAGS = -12
    ;; A copy of the port's clipping region: its handle.
    CLIP = -10
    ;; The port that was in use.
    PORT = -6
    ;; The flags of the record's handle: a byte.
    RECORD_FLAGS = -2
    ;; The last of the parameters: the record's handle.
    RECORD = 8
    ;; The one before it.
    PARAMETERS = 12
.endenum

;; The frame of <TextBoxRoutine>, from A6.
.enum TextBoxCall
    LOCALS = 0
    ;; As <TextRecord::JUSTIFICATION>: a word.
    JUSTIFICATION = 8
    ;; The rectangle's address.
    BOX = 10
    ;; How many characters: a long.
    LENGTH = 14
    ;; Their address.
    TEXT = 18
.endenum

;; The frame of <TENewRoutine>, from A6.
.enum NewTextCall
    LOCALS = 0
    ;; The address of the rectangle that the text is seen in.
    VIEW = 8
    ;; The address of the one that it is laid out in.
    DESTINATION = 12
    ;; The result: the record's handle.
    RESULT = 16
.endenum

;; The frame of <DoText>, from A6.
.enum DoTextFrame
    LOCALS = -16
    ;; The rectangle of a part of a line.
    PART = -16
    ;; The rectangle of a line, but with its left and right both where its first character starts.
    LINE = -8
.endenum

;; What <FindLines> has saved registers in, from A6, and gives back changed.
.enum FindLinesFrame
    LOCALS = 0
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

;; How many bytes <CanMakeRoom> wants free over what they need.
SPARE_ROOM = 128

;; How much room there has to be for any call, besides what <CanMakeRoom> adds.
CALL_ROOM = 127

;; Of the high byte of <TextRecord::RECALCULATE>, set for a text that follows the caret, by <TEAutoViewRoutine>.
SCROLLS_BIT = 6

;; What <FindLines> takes as the change to find all lines again.
ALL_LINES = $8002

;; The left end of what is drawn for a line's first character, so that it is all of the view.
FAR_LEFT = $8002

;; The right end of what is drawn for its last one.
FAR_RIGHT = $7FFE

;; The right end of what is erased under the last line.
ERASE_RIGHT = $7FF0

;; How far the mouse has to be beside the view for the text to scroll, over and under it by half a line.
SCROLL_EDGE = 8

;; What the backspace key gives.
BACKSPACE_CHARACTER = 8

;; Gets the handle of a text's characters: the TEGetText trap. It isn't a copy.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter, (a7) = the characters' handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TEGetText
    bsr.w BeginWith4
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
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [EditCall::RECORD,a6],a4
    movea.l [a4],a3
    movea.l [TextRecord::TEXT,a3],a0
    Trap DisposHandle
    movea.l a4,a0
    Trap DisposHandle
    moveq #4,d0
    bra.w TextBoxRoutine::EndCall
.endproc

;; Draws a text in a rectangle, with a new line wherever one is full: the TextBox trap. If there isn't room enough in
;; memory, it draws nothing.
;; In: 4(a7) = where the lines are put, a word as <TextRecord::JUSTIFICATION>, 6(a7) = the rectangle's address, 10(a7) =
;;   how many characters, a long, 14(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TextBoxRoutine
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    moveq #NEW_TEXT_BYTES,d0
    addi.l #SPARE_ROOM,d0
    add.l [TextBoxCall::LENGTH,a6],d0
    bsr.w CanMakeRoom
    bne.w Leave
    movea.l [TextBoxCall::TEXT,a6],a0
    move.l [TextBoxCall::LENGTH,a6],d0
    blt.w Leave

    ; A text without a return that fits in the rectangle is drawn without a record.
    beq IsOneLine
    NextCharacter:
    cmpi.b #RETURN_CHARACTER,[a0]+
    beq WithRecord
    subq.l #1,d0
    bne NextCharacter
    IsOneLine:
    subq.w #2,a7
    move.l [TextBoxCall::TEXT,a6],-[a7]
    clr.w -[a7]
    move.w [TextBoxCall::LENGTH + 2,a6],-[a7]
    Trap TextWidth
    move.w [a7]+,d3
    movea.l [TextBoxCall::BOX,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    subq.w #1 + 1,d0
    cmp.w d3,d0
    ble WithRecord
    move.l a0,-[a7]
    Trap EraseRect

    ; Under the top by what the font has above its base line, and 1 to the right.
    subq.w #FONT_INFO_BYTES,a7
    move.l a7,-[a7]
    Trap GetFontInfo
    move.w [a7]+,d0
    addq.w #FONT_INFO_BYTES - 2,a7
    movea.l [TextBoxCall::BOX,a6],a0
    move.l [a0],-[a7]
    add.w d0,[a7]
    addq.w #1,[2,a7]
    Trap MoveTo
    tst.w [TextBoxCall::JUSTIFICATION,a6]
    beq AtLeft

    ; Moves the pen on by all or half of what is left.
    movea.l [TextBoxCall::BOX,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    sub.w d3,d0
    subq.w #1,d0
    tst.w [TextBoxCall::JUSTIFICATION,a6]
    bmi AllOfIt
    asr.w #1,d0
    AllOfIt:
    move.w d0,-[a7]
    clr.w -[a7]
    Trap Move
    AtLeft:
    move.l [TextBoxCall::TEXT,a6],-[a7]
    clr.w -[a7]
    move.w [TextBoxCall::LENGTH + 2,a6],-[a7]
    Trap DrawText
    Leave:
    bra Done
    WithRecord:
    subq.w #4,a7
    move.l [TextBoxCall::BOX,a6],-[a7]
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    Trap EraseRect
    Trap TENew
    movea.l [a7]+,a4
    movea.l [a4],a0
    move.w [TextBoxCall::JUSTIFICATION,a6],[TextRecord::JUSTIFICATION,a0]
    move.l [TextBoxCall::LENGTH,a6],d0
    beq Drawn
    move.l [TextBoxCall::TEXT,a6],-[a7]
    move.l d0,-[a7]
    move.l a4,-[a7]
    Trap TESetText
    move.l [TextBoxCall::BOX,a6],-[a7]
    move.l a4,-[a7]
    Trap TEUpdate
    Drawn:
    move.l a4,-[a7]
    Trap TEDispose
    Done:
    moveq #2 + 4 + 4 + 4,d0
    EndCall:
    bra.w TECalTextRoutine::Leave
.endproc

;; Gives a text a copy of characters: the TESetText trap. The selection is an insertion point after them. Nothing is
;; drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetTextRoutine
    bsr.w BeginWith12
    move.l [a2]+,d0
    move.w d0,[TextRecord::START,a3]
    move.w d0,[TextRecord::END,a3]
    move.w d0,[TextRecord::LENGTH,a3]
    movea.l [a2]+,a0
    movea.l [TextRecord::TEXT,a3],a1
    bclr #LOCKED_BIT,[a1]
    Trap PtrToXHand
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    bsr FindAllLines
    EndCall:
    bra.w TEInsert::EndCall

    ;; Breaks all of the text into lines.
    ;; In: a3 = the <TextRecord>, a4 = its handle
    ;; Out: a3 = the <TextRecord>, which can have moved
    FindAllLines:
    move.l [TextRecord::START,a3],-[a7]

    ; From the start, but leaves the selection as it is.
    clr.w [TextRecord::START,a3]
    move.w #ALL_LINES,d7
    clr.l [TextRecord::LINE_STARTS,a3]
    bsr.w FindLines
    move.l [a7]+,[TextRecord::START,a3]
    rts
.endproc

;; Breaks all of a text into lines, after a change of its characters, font or rectangle: the TECalText trap. Nothing is
;; drawn.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECalTextRoutine
    bsr.w BeginWith4
    bsr TESetTextRoutine::FindAllLines

    ;; Ends a call whose only parameter is the record's handle.
    EndWithOne:
    moveq #4,d0

    ;; Ends a call that <BeginTextCall> began, and returns to its caller.
    ;; In: d0 = how many bytes of parameters to take off the stack, a word
    EndTextCall:
    movea.l [EditCall::RECORD,a6],a4
    movea.l [a4],a3
    move.w d0,d4
    movea.l [TextRecord::TEXT,a3],a0
    move.b [EditCall::TEXT_FLAGS,a6],[a0]
    move.l [EditCall::CLIP,a6],-[a7]
    move.l [a7],-[a7]
    Trap SetClip
    Trap DisposRgn
    move.b [EditCall::RECORD_FLAGS,a6],[a4]
    move.l [EditCall::PORT,a6],-[a7]
    Trap SetPort
    move.w d4,d0

    ;; Ends a call that has only saved the registers.
    Leave:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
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
    bsr.w BeginWith12
    bsr.w HideCaret
    bsr.w InvertSelection
    move.w [EditCall::PARAMETERS + 2,a6],[TextRecord::END,a3]
    move.w [EditCall::PARAMETERS + 4 + 2,a6],[TextRecord::START,a3]
    bsr.w BeginTextCall::LimitSelection
    bsr.w ShowCaret
    bsr.w InvertSelection
    bsr.w ShowSelection
    bra.w TESetTextRoutine::EndCall
.endproc

;; Makes a text without characters, in the port that is in use and with its font: the TENew trap.
;; In: 4(a7) = the address of the rectangle that it is seen in, 8(a7) = the address of the one that it is laid out in
;; Out: a7 = without the parameters, (a7) = the <TextRecord>'s handle, or 0 if there is no room, a long that the caller
;;   has made room for
;; Keeps: d3-d7, a2-a6
.proc TENewRoutine
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    clr.l [NewTextCall::RESULT,a6]
    moveq #NEW_TEXT_BYTES,d0
    Trap NewHandle, CLEAR
    bmi Done
    movea.l a0,a4
    bset #LOCKED_BIT,[a4]
    movea.l [a4],a3
    moveq #0,d0
    Trap NewHandle
    move.l a0,[TextRecord::TEXT,a3]
    lea [a3],a0
    movea.l [NewTextCall::DESTINATION,a6],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    movea.l [NewTextCall::VIEW,a6],a2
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
    lea [ScrollWithMouse,pc],a0
    move.l a0,[TextRecord::CLICK_LOOP,a3]
    bclr #LOCKED_BIT,[a4]
    move.l a4,[NewTextCall::RESULT,a6]
    Done:
    moveq #4 + 4,d0
    bra.w TECalTextRoutine::Leave
.endproc

;; Draws the lines of a text that a rectangle touches: the TEUpdate trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the rectangle's address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEUpdateRoutine
    bsr.w BeginWith8
    movea.l [a2]+,a0
    bsr.w DrawLinesIn
    bra.w TEScrollRoutine::EndCall
.endproc

;; Finds the word at the place of a double click, or for another click just the place.
;; In: d6 = the place, a word, d5 = negative for a double click, a long, d2 = the <WordUse>, a3 = the <TextRecord>
;; Out: d0 = the place where it starts, d1 = the place where it ends, words, d2 = changed
.proc FindClickedWord
    move.w d6,d0
    move.w d6,d1
    tst.l d5
    bpl Done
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
    bsr.w BeginWith10
    move.l [EditCall::PARAMETERS + 2,a6],[TextRecord::MOUSE,a3]
    bsr.w FindPlace
    bsr.w HideCaret

    ; A second click soon after the last one at the same place selects words. The highest bit of D5 says so.
    subq.w #4,a7
    Trap TickCount
    move.l [a7],d0
    sub.l [TextRecord::CLICK_TICKS,a3],d0
    cmp.l [DoubleTime].w,d0
    sle d5
    cmp.w [TextRecord::CLICK_PLACE,a3],d6
    seq d1
    and.b d1,d5
    ror.l #8,d5
    move.w d6,[TextRecord::CLICK_PLACE,a3]
    move.l [a7]+,[TextRecord::CLICK_TICKS,a3]
    tst.b [EditCall::PARAMETERS,a6]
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
    bra Change
    NewSelection:
    bsr InvertSelection
    moveq #WordUse::CLICK,d2
    bsr FindClickedWord
    movem.w d0-d1,[TextRecord::START,a3]

    ; The two ends of the first word stay selected: A2 its start and A4 its end.
    movea.w d0,a2
    movea.w d1,a4
    move.w d6,d5
    move.b [TextRecord::CLICK_KIND,a3],[TextRecord::CLICK_KIND + 1,a3]
    bsr.w ShowCaret
    bsr.w InvertSelection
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
    PointKnown:
    bsr FindPlace
    cmp.w d6,d5
    beq NextLook
    bsr.w HideCaret
    Change:
    moveq #WordUse::DRAG,d2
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
    bge AfterLast
    add.w d0,d0
    bpl InLine
    moveq #0,d6
    rts
    AfterLast:
    move.w [TextRecord::LENGTH,a3],d6
    rts
    InLine:
    movem.w [TextRecord::LINE_STARTS,a3,d0.w],d3-d4
    moveq #TextAction::FIND,d7
    bsr.w DoText
    move.w d0,d6
    rts
.endproc

;; Finds the place in a line that the mouse is at: <DoText> with <TextAction::FIND>.
;; In: d0 = twice the line's number, a word, a3 = the <TextRecord>, a6 = <DoTextFrame>'s frame
.proc FindInLine
    movem.l d2-d7/a2-a4,-[a7]
    lea [TextRecord::LINE_STARTS,a3,d0.w],a2
    move.w d3,d4
    move.w [a2],d3
    moveq #0,d4
    move.w d3,d4
    addq.w #1,d4
    bsr.w FindLineBox
    move.w [DoTextFrame::LINE + Rectangle::LEFT,a6],d5

    ; One character more each time, until the mouse is in the rectangle from the line's start on.
    NextCharacter:
    bsr.w FindPartBox
    subq.w #2,a7
    move.l [TextRecord::MOUSE,a3],-[a7]
    pea [TextRecord::SELECTION,a3]
    Trap PtInRect
    tst.b [a7]+
    bne Found
    move.w [DoTextFrame::PART + Rectangle::RIGHT,a6],d5
    addq.w #1,d4
    cmp.w [2,a2],d4
    bls NextCharacter
    moveq #1,d4
    bra Before

    ; At the end of a line, a return stays after the place.
    Found:
    sf [TextRecord::CLICK_KIND,a3]
    cmpi.w #FAR_RIGHT,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    bne CheckHalf
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    cmpi.b #RETURN_CHARACTER,[-1,a0,d4.l]
    beq Before

    ; In the left half of the character, the place is before it.
    CheckHalf:
    move.w [DoTextFrame::PART + Rectangle::RIGHT,a6],d0
    sub.w [TextRecord::MOUSE + Point::ACROSS,a3],d0
    sub.w [TextRecord::MOUSE + Point::ACROSS,a3],d0
    add.w d5,d0
    blt Give
    Before:
    subq.w #1,d4
    st [TextRecord::CLICK_KIND,a3]
    Give:
    move.w d4,d0
    bra DrawLines::EndDoText
.endproc

;; Draws characters: <DoText> with <TextAction::DRAW>.
.proc DrawLines
    bsr.w LimitToView
    bsr FindFirstLine
    NextLine:
    bsr FindPart
    bls EndDoText
    pea [TextRecord::SELECTION,a3]
    Trap EraseRect
    move.l [DoTextFrame::PART,a6],-[a7]
    move.w [TextRecord::ASCENT,a3],d0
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
    addq.w #2,a2
    move.w [a2],d3
    bra NextLine

    ;; Ends <DoText>.
    ;; Out: a0 = the port in use
    EndDoText:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a5],a0
    movea.l [a0],a0
    rts
.endproc

;; Finds the rectangle of the characters that are in one line, for <TextRecord::SELECTION>, and moves the pen there.
;; In: d3 = the first one's place, d5 = the place after the last one, words, a2 = the line's entry in
;;   <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a6 = <DoTextFrame>'s frame
;; Out: d4 = the place where the line's part ends, d0 = changed, d6-d7 = changed, carry or zero = set if there are none
.proc FindPart
    bsr.w FindLineBox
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
    NextLine:
    cmp.w [2,a2],d3
    bls LineFound
    addq.w #2,a2
    bra NextLine

    ; The place where a line ends is taken as the start of the next one.
    LineFound:
    bne Done
    addq.w #2,a2
    Done:
    rts
.endproc

;; Draws, inverts or finds something in a text.
;; In: d7 = one of <TextAction>, a word, d3 = the first place, d4 = the last place, words, a3 = the <TextRecord>, d0 =
;;   twice the line's number, a word, for <TextAction::FIND>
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
    cmpi.b #RETURN_CHARACTER,[-1,a0,d3.l]
    beq LineKnown
    bra AtEnd
    InText:
    tst.b [TextRecord::CLICK_KIND + 1,a3]
    bne LineKnown
    AtEnd:
    subq.w #2,a2
    LineKnown:
    bsr.w FindPart

    ; It is a pixel wide, left of the character.
    move.w [DoTextFrame::PART + Rectangle::LEFT,a6],d0
    move.w d0,[TextRecord::SELECTION + Rectangle::RIGHT,a3]
    subq.w #1,d0
    move.w d0,[TextRecord::SELECTION + Rectangle::LEFT,a3]
    bra.w DrawLines::EndDoText
    Invert:
    bsr.w LimitToView
    bsr.w FindFirstLine
    NextLine:
    bsr.w FindPart
    bls Done
    move.l [TextRecord::HILITE_HOOK,a3],d0
    bsr.w InvertPart
    addq.w #2,a2
    move.w [a2],d3
    bra NextLine
    Done:
    bra.w DrawLines::EndDoText
.endproc

;; Finds the rectangle of a line, and where it starts.
;; In: a2 = the line's entry in <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a6 = <DoTextFrame>'s frame
;; Out: DoTextFrame::LINE = the rectangle, but with the left also as its right, d0-d1 = changed, d6-d7 = changed, a0-a1
;;   = changed
.proc FindLineBox
    lea [TextRecord::LINE_STARTS,a3],a0
    move.l a2,d0
    sub.l a0,d0
    asr.l #1,d0
    move.w [TextRecord::LINE_HEIGHT,a3],d1
    mulu d1,d0

    ; The address of <DoTextFrame::LINE> goes to A1.
    lea [TextRecord::VIEW,a3],a0
    lea [a6],a1
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    add.w d0,[a1]
    move.w [a1],[4,a1]
    add.w d1,[4,a1]
    tst.w [TextRecord::JUSTIFICATION,a3]
    beq StartKnown
    bsr MeasureWholeLine

    ; What the line leaves free goes before it, or half of that.
    move.w [TextRecord::DESTINATION + Rectangle::RIGHT,a3],d1
    sub.w [TextRecord::DESTINATION + Rectangle::LEFT,a3],d1
    sub.w d0,d1
    subq.w #1,d1
    tst.w [TextRecord::JUSTIFICATION,a3]
    bmi AllOfIt
    asr.w #1,d1
    AllOfIt:
    add.w d1,[DoTextFrame::LINE + Rectangle::LEFT,a6]
    add.w d1,[DoTextFrame::LINE + Rectangle::RIGHT,a6]
    StartKnown:
    addq.w #1,[DoTextFrame::LINE + Rectangle::LEFT,a6]
    move.w [DoTextFrame::LINE + Rectangle::LEFT,a6],[DoTextFrame::LINE + Rectangle::RIGHT,a6]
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
;; Out: d0 = the width, a word, d6-d7 = changed
.proc MeasureLine
    move.l [MeasureLineVector].w,-[a7]
    rts

    ;; What <MeasureLineVector> holds.
    Standard:
    cmp.w [TextRecord::LENGTH,a3],d6
    beq None
    cmp.w d6,d7
    bls None
    NextSpace:
    subq.w #1,d7
    cmp.w d6,d7
    beq EndKnown
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    and.l [IsWordEnd + 2,pc],d7
    cmpi.b #' ',[0,a0,d7.l]
    bls NextSpace
    EndKnown:
    addq.w #1,d7

    ;; Finds how wide they are with the spaces.
    MeasureAll:
    cmp.w d6,d7
    bls None
    subq.w #2,a7
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    and.l [IsWordEnd + 2,pc],d6
    adda.l d6,a0
    move.l a0,-[a7]
    clr.w -[a7]
    move.w d7,-[a7]
    sub.w d6,[a7]
    Trap TextWidth
    move.w [a7]+,d0
    rts
    None:
    moveq #0,d0
    rts
.endproc

;; Finds the rectangle of some of a line's characters, and moves the pen to its bottom right.
;; In: d3 = the first one's place, d4 = the place after the last one, words, a2 = the line's entry in
;;   <TextRecord::LINE_STARTS>, a3 = the <TextRecord>, a6 = <DoTextFrame>'s frame with <DoTextFrame::LINE>
;; Out: DoTextFrame::PART = the rectangle, TextRecord::SELECTION = the same, but for the first and last character of a
;;   line as wide as the view, Scratch8 = its left, a word, d0 = changed, d6-d7 = changed, a0-a1 = changed
.proc FindPartBox
    move.w [a2],d6
    move.w d3,d7
    bsr MeasureLine::MeasureAll
    lea [a6],a0
    lea [DoTextFrame::LINE,a6],a1
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    add.w d0,[2,a1]
    move.w d4,d7
    bsr MeasureLine::MeasureAll
    add.w d0,[DoTextFrame::PART + Rectangle::RIGHT,a6]
    lea [DoTextFrame::LINE,a6],a0
    lea [TextRecord::LINE_HEIGHT,a3],a1
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.w [Rectangle::LEFT,a1],[Scratch8].w
    move.l [Rectangle::BOTTOM,a1],-[a7]
    cmp.w [a2],d3
    bne NotFirst
    move.w #FAR_LEFT,[Rectangle::LEFT,a1]
    NotFirst:
    cmp.w [2,a2],d4
    bne NotLast
    move.w #FAR_RIGHT,[Rectangle::RIGHT,a1]
    NotLast:
    Trap MoveTo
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
    add.w [TextRecord::LINE_HEIGHT,a3],d0
    subq.w #1,d0
    bsr FindLine
    bge Done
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
;; Out: d0 = the line's number from 0, a word, and the flags of its comparison with the number of lines
;; Keeps: d1-d7, a0-a7
.proc FindLine
    sub.w [a3],d0
    ext.l d0
    divs [TextRecord::LINE_HEIGHT,a3],d0
    cmp.w [TextRecord::LINES,a3],d0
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

;; Begins a call with 12 bytes of parameters: <BeginTextCall> with them.
.proc BeginWith12
    moveq #12,d1
    bra BeginTextCall
.endproc

;; Begins a call with 10 bytes of parameters: <BeginTextCall> with them.
.proc BeginWith10
    moveq #10,d1
    bra BeginTextCall
.endproc

;; Begins a call with 8 bytes of parameters: <BeginTextCall> with them.
.proc BeginWith8
    moveq #8,d1
    bra BeginTextCall
.endproc

;; Begins a call with 6 bytes of parameters: <BeginTextCall> with them.
.proc BeginWith6
    moveq #6,d1
    bra BeginTextCall
.endproc

;; Begins a call with 4 bytes of parameters: <BeginTextCall> with them.
.proc BeginWith4
    moveq #4,d1
.endproc

;; Begins a call: makes its <EditCall> frame, locks the record and the characters, and sets the port up. If there is no
;; room for a small block, the call ends here, and nothing is done. But this routine's return address is still on the
;; stack then, so that the registers come back wrong.
;; In: (a7) = the return address of this routine, 4(a7) = that of the call itself, 8(a7) = the <TextRecord>'s handle,
;;   d1 = how many bytes of parameters the call has
;; Out: a6 = the frame, a4 = the <TextRecord>'s handle, a3 = the <TextRecord>, a2 = the address of the parameters before
;;   the handle, d0 = the place where the selection ends, a word
.proc BeginTextCall
    movea.l [a7]+,a0
    link a6,#EditCall::LOCALS
    movem.l d2-d7/a2-a4,-[a7]
    move.l a0,-[a7]
    moveq #CALL_ROOM,d0
    bsr.w CanMakeRoom
    beq HasRoom
    move.w d1,d0
    bra.w TECalTextRoutine::Leave
    HasRoom:
    movea.l [EditCall::RECORD,a6],a4
    movea.l [a4],a3
    move.b [a4],[EditCall::RECORD_FLAGS,a6]
    pea [EditCall::PORT,a6]
    Trap GetPort
    movea.l a4,a0
    Trap HLock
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
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [TextRecord::FONT,a3],[DrawingPort::FONT,a0]
    move.l [TextRecord::MODE,a3],[DrawingPort::TEXT_MODE,a0]
    movea.l [TextRecord::TEXT,a3],a0
    move.b [a0],[EditCall::TEXT_FLAGS,a6]
    Trap HLock
    Trap GetHandleSize
    move.w d0,[TextRecord::LENGTH,a3]

    ;; Keeps the selection in the text, and in order.
    ;; In: a3 = the <TextRecord>, a6 = <EditCall>'s frame
    ;; Out: a2 = the address of the parameters before the handle, d0 = the place where the selection ends, a word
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
    lea [EditCall::PARAMETERS,a6],a2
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
    bsr.w BeginWith4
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
    EndCall:
    bra.w TECalTextRoutine::EndWithOne
.endproc

;; Moves the selection to TextEdit's scrap: the TECut trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TECut
    bsr.w BeginWith4
    move.l a4,-[a7]
    Trap TECopy
    move.l a4,-[a7]
    Trap TEDelete
    bra TECopyRoutine::EndCall
.endproc

;; Removes the selection: the TEDelete trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEDeleteRoutine
    bsr.w BeginWith4
    bsr.w HideCaret
    bsr RemoveSelection
    bsr DrawChange
    bsr.w ShowCaret
    bsr.w ShowSelection
    bra TECopyRoutine::EndCall
.endproc

;; Removes the selected characters, without drawing.
;; In: a3 = the <TextRecord>
;; Out: d7 = how many there were, a word, a2 = changed
.proc RemoveSelection
    bsr OrderSelection
    move.w d0,d7
    sub.w [a2],d7
    beq Done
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

;; Finds the lines again after a change, and draws those that are different.
;; In: d7 = how many characters fewer there are, a word, a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a3 = the <TextRecord>, which can have moved, d2-d4 = changed, d7 = changed
.proc DrawChange
    move.w [TextRecord::LINES,a3],-[a7]
    bsr.w FindLines
    move.w d2,d3

    ; Erases from the end of the last line now to the end of what was the last one.
    move.w [a7]+,d0
    mulu [TextRecord::LINE_HEIGHT,a3],d0
    add.w [a3],d0
    lea [TextRecord::LINE_HEIGHT,a3],a0
    move.w #ERASE_RIGHT,-[a0]
    move.w d0,-[a0]
    move.w [TextRecord::LINES,a3],d0
    mulu [TextRecord::LINE_HEIGHT,a3],d0
    add.w [a3],d0
    move.w #FAR_LEFT,-[a0]
    move.w d0,-[a0]
    move.l a0,-[a7]
    Trap EraseRect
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

;; Finds how wide the characters from the line's start are.
;; In: d6 = the line's start, d7 = the place after the last one, words, a3 = the <TextRecord>
;; Out: d0 = the width, a word, d1-d2 = changed, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MeasureUpTo
    movem.l d6-d7,-[a7]
    bsr.w MeasureLine
    movem.l [a7]+,d6-d7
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

    ; Adds word for word, until the line is too wide, a return, or the end of the text.
    NextWord:
    move.w d7,d0
    moveq #WordUse::LINE_END,d2
    bsr.w FindWord
    move.w d1,d7
    tst.b [TextRecord::RETURN_ONLY,a3]
    bne Fits
    bsr MeasureUpTo
    cmp.w d4,d0
    bge LineFull
    Fits:
    move.w d7,d5
    addq.w #1,a2
    cmp.w [TextRecord::LENGTH,a3],d7
    beq Done
    movea.l [TextRecord::TEXT,a3],a0
    movea.l [a0],a0
    and.l [IsWordEnd + 2,pc],d7
    cmpi.b #RETURN_CHARACTER,[0,a0,d7.l]
    beq LineFull
    addq.w #1,d7
    bra NextWord
    LineFull:
    move.w a2,d0
    beq ShortenWord
    addq.w #1,d5
    Done:
    move.w d5,d0
    movem.l [a7]+,d1-d7/a1-a2
    rts

    ; A word that is too wide for a line by itself is cut.
    ShortenWord:
    subq.w #1,d7
    bsr MeasureUpTo
    cmp.w d0,d4
    ble ShortenWord
    move.w d7,d5
    bra Done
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
    link a6,#0
    movem.l d2-d6/a2,-[a7]
    movea.l a4,a0
    Trap GetHandleSize
    move.l d0,d5
    lea [TextRecord::LINES,a3],a2
    clr.w [a2]+
    move.w [TextRecord::LENGTH,a3],[FindLinesFrame::LAST_CHANGED,a6]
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
    NextLine:
    cmp.w [TextRecord::LENGTH,a3],d6
    bcc Finish
    bsr.w FindLineEnd
    EndFound:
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
;; In: a3 = the <TextRecord>, a4 = its handle, a2 = an address in it, d5 = how many bytes it has, a long
;; Out: a3 = the <TextRecord>, a2 = the address in it, which can have moved, d5 = how many bytes it has, d0 = changed,
;;   a0 = changed
.proc AddLine
    addq.w #1,[TextRecord::LINES,a3]
    movea.l a4,a0
    moveq #NEW_TEXT_BYTES,d0
    add.w [TextRecord::LINES,a3],d0
    add.w [TextRecord::LINES,a3],d0
    cmp.l d0,d5
    bge Done
    suba.l a3,a2
    addq.l #MORE_LINES_BYTES,d0
    move.l d0,d5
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
    st [TextRecord::CARET_STATE + 1,a3]
    tst.b [TextRecord::CARET_STATE,a3]
    bne AddLine::Done
    st [TextRecord::CARET_STATE,a3]
    Invert:
    bra HideCaret::InvertCaret
.endproc

;; Takes the caret away, if it is drawn.
;; In: a3 = the <TextRecord>
;; Keeps: d0-d7, a2-a7
.proc HideCaret
    tst.b [TextRecord::ACTIVE,a3]
    beq AddLine::Done
    sf [TextRecord::CARET_STATE + 1,a3]
    tst.b [TextRecord::CARET_STATE,a3]
    beq AddLine::Done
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
    rts
.endproc

;; Shows the selection of a text, or has <TEIdleRoutine> show the caret: the TEActivate trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEActivateRoutine
    bsr.w BeginWith4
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
    bsr.w BeginWith4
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
    bsr.w BeginWith4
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

;; Replaces the selection by TextEdit's scrap: the TEPaste trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TEPaste
    bsr.w BeginWith4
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
;; In: d6 = their address, d5 = how many, a long, a3 = the <TextRecord>, a4 = its handle, a6 = <EditCall>'s frame
;; Out: a3 = the <TextRecord>, which can have moved, d2-d4 = changed, d7 = changed, a2 = changed
.proc ReplaceSelection
    ; D7 isn't set yet, so what the program had in it goes into how much room has to be free.
    move.w d7,d0
    ext.l d0
    neg.l d0
    add.l d5,d0
    bsr CanMakeRoom
    bne Done
    bsr.w HideCaret
    bsr.w InvertSelection
    bsr.w OrderSelection
    move.w d0,d7
    sub.w [a2],d7
    bsr PushMunger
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
    Done:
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

;; Finds if there is room for some bytes, and a sixteenth more and <SPARE_ROOM>.
;; In: d0 = how many bytes, a long, or less than 0 for none
;; Out: d0 = 0 if there is, or an error, and the zero flag for it, d2 = changed, a0 = changed
.proc CanMakeRoom
    move.l d0,d2
    bmi Enough
    asr.l #4,d2
    add.l d2,d0
    addi.l #SPARE_ROOM,d0
    Trap NewHandle
    bne Done
    Trap DisposHandle
    Enough:
    moveq #0,d0
    Done:
    rts
.endproc

;; Puts characters in before the selection, without drawing.
;; In: d6 = their address, d5 = how many, a long, a3 = the <TextRecord>, d7 = 0
;; Out: d7 = 0 less how many were put in, a word, d0 = changed, d2 = changed
.proc InsertCharacters
    move.l d5,d0
    bsr CanMakeRoom
    bne Done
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
    Done:
    rts
.endproc

;; Puts characters in before the selection: the TEInsert trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEInsert
    bsr.w BeginWith12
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
    bsr.w BeginWith6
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

;; Sets where a text's lines are put: the TESetJust trap. Nothing is drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = a word as <TextRecord::JUSTIFICATION>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetJust
    bsr.w BeginWith6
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
    bsr.w BeginWith8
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
    bsr.w ShowCaret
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

;; Moves a text in its view, but no further than its ends: the TEPinScroll trap. Up and to the left it goes wrong: the
;; distance that is too much is added instead of taken off.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how far down, a word, 10(a7) = how far to the right, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEPinScroll
    bsr.w BeginWith8
    bsr.w HideCaret
    move.w [a2],d0
    bpl Down

    ; Up: no more than what is under the view.
    move.w [TextRecord::LINE_HEIGHT,a3],d1
    mulu [TextRecord::LINES,a3],d1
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
    bsr.w ShowCaret
    bra.w TEScrollRoutine::EndCall
.endproc

;; Moves a text so that its selection can be seen, if it follows the caret (<SCROLLS_BIT>): the TESelView trap.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc TESelView
    bsr.w BeginWith4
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
    move.w [TextRecord::LINE_HEIGHT,a3],d0
    sub.w d0,[Rectangle::BOTTOM,a2]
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
    bsr.w TEPinScroll
    Done:
    rts
.endproc

;; Sets if a text follows the caret, and the mouse while it selects: the TEAutoView trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = whether it does, a Boolean in the high byte of a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEAutoViewRoutine
    bsr.w BeginWith6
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
    move.w [TextRecord::LINE_HEIGHT,a3],d5
    moveq #0,d4
    lea [TextRecord::SELECTION,a3],a0
    lea [Scratch8 + 8].w,a2
    move.l -[a0],-[a2]
    move.l -[a0],-[a2]
    move.l a2,-[a7]
    move.w #-SCROLL_EDGE & $FFFF,-[a7]
    move.w d5,d0
    asr.w #1,d0
    neg.w d0
    move.w d0,-[a7]
    Trap InsetRect
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.w [a7]+,d6
    move.w [a7]+,d7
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
    neg.w d5
    Down:
    bra Scroll
    ToLeft:
    neg.w d5
    ToRight:
    exg d4,d5
    Scroll:
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.l [EditCall::RECORD,a6],-[a7]
    bsr.w TEPinScroll
    bra GoOn
.endproc
