; retrocore: style=strict
;; Macintosh SE ROM: TextEdit, the calls for editing short texts ($4106E4-$410C3D)
;;
;; A <TextRecord> has the text, the rectangles that it is laid out and seen in, the selection, and the place where each
;; line starts. <BeginTextCall> and <TECalTextRoutine::EndTextCall> are around nearly every call: they lock the record
;; and the text, and set the port up.
;;
;; <DoText> draws the lines, inverts the selection, and finds the caret and the place of a click, and <FindLines> breaks
;; the text into lines. Both can be replaced (<TEDoText>, <TERecal>), as can what they are made of: <MeasureLine>,
;; <FindWord>, <FindLineEnd>, <FindCharacter> and <MeasureCharacters>.
;;
;; A text that <TEStyleNew> has made can have several styles: <TextStyles>. Its record has -1 for <TextRecord::SIZE>,
;; and a handle to the styles in place of the font.
;;
;; If the value of <MenuTextSide> says that text starts at the right, a line's runs of characters are put from the right
;; to the left. The characters in each run are drawn as ever.
;;
;; *Inside Macintosh*, Volumes III, IV and V (INSIDEMAC3, INSIDEMAC4, INSIDEMAC5), list the calls.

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
    LOCALS = -24
    ;; The port's color for drawing: red, green and blue, words.
    COLOR = -24
    ;; Its size of text: a word.
    SIZE = -18
    ;; Its style: <TextStyle>'s bits in the high byte of a word.
    STYLE = -16
    ;; Its font: a word.
    FONT = -14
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
    ;; For a call by <TEDispatch>, the <StyleCall>: a word.
    SELECTOR = 8
    ;; For such a call, the record's handle.
    RECORD_AFTER_SELECTOR = 10
    ;; For such a call, the parameter before the handle.
    PARAMETERS_AFTER_SELECTOR = 14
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

;; The frame of <DoText>, from A6. The rectangle that it works on is <TextRecord::SELECTION>.
.enum DoTextFrame
    LOCALS = -4
    ;; Where the line's first character starts, across: a word.
    START = -4
    ;; The left end of the part of a line that <FindPartBox> found, before it is stretched: a word.
    PART_LEFT = -2
.endenum

;; The frame of <FindLines>, from A6.
.enum FindLinesFrame
    LOCALS = -14
    ;; How many lines there were: a word.
    OLD_LINES = -14
    ;; The entry in <TextRecord::LINE_STARTS> of the first old line that stays.
    REST = -12
    ;; A handle to the new lines.
    NEW_LINES = -8
    ;; The place from which on the text has to be drawn: a word.
    FIRST_CHANGED = -4
    ;; The place up to which it has: a word.
    LAST_CHANGED = -2
.endenum

;; What a styled text's <TextRecord> has in place of a font: a handle to its <TextStyles>.
.enum StyledText
    ;; Also: teStylesH (INSIDEMAC5)
    STYLES = 74
.endenum

;; The styles of a text. A run is a number of characters after each other that have the same style.
.enum TextStyles
    ;; How many runs there are: a word.
    ;; Also: nRuns (INSIDEMAC5)
    RUNS = 0
    ;; How many styles the table has: a word.
    ;; Also: nStyles (INSIDEMAC5)
    STYLES = 2
    ;; A handle to the table: a <StyleEntry> for each style.
    ;; Also: styleTab (INSIDEMAC5)
    TABLE = 4
    ;; A handle to the heights of the lines: a <LineSize> for each line, and one for the end.
    ;; Also: lhTab (INSIDEMAC5)
    LINES = 8
    ;; For the program's use.
    ;; Also: teRefCon (INSIDEMAC5)
    REFERENCE = 12
    ;; A handle to the style for an insertion point, which this ROM doesn't use.
    ;; Also: nullStyle (INSIDEMAC5)
    INSERTION_STYLE = 16
    ;; The runs, a <StyleRun> for each, and one with the end of the last.
    ;; Also: runs (INSIDEMAC5)
    STARTS = 20
.endenum

;; A run of characters in one style.
.enum StyleRun
    ;; The place of its first character: a word. After the last run, this is the text's end, or one more.
    ;; Also: startChar (INSIDEMAC5)
    START = 0
    ;; The number of its <StyleEntry> from 0: a word, -1 after the last run.
    ;; Also: styleIndex (INSIDEMAC5)
    STYLE = 2
    ;; How many bytes this has.
    ;; Also: stStartSize (INSIDEMAC5)
    BYTES = 4
.endenum

;; The bytes of <TextStyles> with one run and the end.
ONE_RUN_BYTES = TextStyles::STARTS + 2 * StyleRun::BYTES

;; A style in a text's table.
.enum StyleEntry
    ;; How many runs have it: a word.
    ;; Also: stCount (INSIDEMAC5)
    COUNT = 0
    ;; How high a line is in it: a word.
    ;; Also: stHeight (INSIDEMAC5)
    HEIGHT = 2
    ;; How far under a line's top its base line is: a word.
    ;; Also: stAscent (INSIDEMAC5)
    ASCENT = 4
    ;; The font: a word.
    ;; Also: stFont (INSIDEMAC5)
    FONT = 6
    ;; The style: <TextStyle>'s bits in the high byte of a word.
    ;; Also: stFace (INSIDEMAC5)
    STYLE = 8
    ;; The size in points: a word.
    ;; Also: stSize (INSIDEMAC5)
    SIZE = 10
    ;; The color: red, green and blue, words.
    ;; Also: stColor (INSIDEMAC5)
    COLOR = 12
.endenum

;; How many bytes a <StyleEntry> has.
;; Also: stRecSize (INSIDEMAC5)
STYLE_ENTRY_BYTES = 18

;; A line's height in a styled text.
.enum LineSize
    ;; The height of its highest style: a word, whose top bit says that a program has set both.
    ;; Also: lhHeight (INSIDEMAC5)
    HEIGHT = 0
    ;; The ascent of that style: a word.
    ;; Also: lhAscent (INSIDEMAC5)
    ASCENT = 2
    ;; How many bytes this has.
    BYTES = 4
.endenum

;; The height in a <LineSize::HEIGHT>.
LINE_HEIGHT_MASK = $7FFF

;; The style that a program gives or gets, in *Inside Macintosh*, Volume V, a record of its own: a <StyleEntry> from the
;; font on.
.enum TextLook
    ;; The font: a word.
    ;; Also: tsFont (INSIDEMAC5)
    FONT = 0
    ;; The style: <TextStyle>'s bits in the high byte of a word.
    ;; Also: tsFace (INSIDEMAC5)
    STYLE = 2
    ;; The size in points: a word.
    ;; Also: tsSize (INSIDEMAC5)
    SIZE = 4
    ;; The color: red, green and blue, words.
    ;; Also: tsColor (INSIDEMAC5)
    COLOR = 6
.endenum

;; How many bytes a <TextLook> has.
;; Also: styleSize (INSIDEMAC5)
TEXT_LOOK_BYTES = 12

;; The styles on the scrap.
.enum ScrapStyles
    ;; How many runs there are: a word.
    ;; Also: scrpNStyles (INSIDEMAC5)
    RUNS = 0
    ;; A <ScrapStyle> for each.
    ;; Also: scrpStyleTab (INSIDEMAC5)
    STYLES = 2
.endenum

;; A run on the scrap, and its style, which can be there more than once.
.enum ScrapStyle
    ;; The place of its first character: a long.
    ;; Also: scrpStartChar (INSIDEMAC5)
    START = 0
    ;; What a <StyleEntry> has from <StyleEntry::HEIGHT> on.
    ;; Also: scrpHeight (INSIDEMAC5)
    HEIGHT = 4
    ;; Also: scrpAscent (INSIDEMAC5)
    ASCENT = 6
.endenum

;; How many bytes a <ScrapStyle> has.
;; Also: scrpRecSize (INSIDEMAC5)
SCRAP_STYLE_BYTES = 20

;; A type of data on the scrap, 'TEXT': characters.
TEXT_SCRAP = 'T' << 24 | 'E' << 16 | 'X' << 8 | 'T'

;; A type of data on the scrap, 'styl': <ScrapStyles>.
STYLES_SCRAP = 's' << 24 | 't' << 16 | 'y' << 8 | 'l'

;; The bits of what <TESetStyle> and <TEReplaceStyle> are to change.
.enum StyleChange
    ;; The font.
    ;; Also: fontBit (INSIDEMAC5)
    FONT = 0
    ;; The style.
    ;; Also: faceBit (INSIDEMAC5)
    STYLE = 1
    ;; The size.
    ;; Also: sizeBit (INSIDEMAC5)
    SIZE = 2
    ;; The color.
    ;; Also: clrBit (INSIDEMAC5)
    COLOR = 3
    ;; The size, by adding to it.
    ;; Also: addSizeBit (INSIDEMAC5)
    ADD_SIZE = 4
.endenum

;; The calls of <TEDispatch>.
.enum StyleCall
    ;; <TEStylePaste>.
    PASTE = 0
    ;; <TESetStyle>.
    SET = 1
    ;; <TEReplaceStyle>.
    REPLACE = 2
    ;; <TEGetStyle>.
    GET = 3
    ;; <TEGetStyleHandle>.
    GET_HANDLE = 4
    ;; <TESetStyleHandle>.
    SET_HANDLE = 5
.endenum

;; What <GetFontInfo> gives: how far the font goes over and under its base line, its widest character and the space
;; between lines, four words.
FONT_INFO_BYTES = 8

;; What a <TextRecord> has before its lines, and room for four words of those.
NEW_TEXT_BYTES = 104

;; By how many bytes <FindMoreLines> makes the block for the new lines longer at a time.
LINE_BLOCK_BYTES = 256

;; How much of the stack <FindCharacterRoutine> leaves free.
TABLE_STACK_ROOM = $0400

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

;; What the backspace key gives.
BACKSPACE_CHARACTER = 8

;; What the arrow keys give: the one down this, and those up, to the right and to the left one less each.
DOWN_ARROW_CHARACTER = $1F

;; The routines of the <StyleCall>s, as words from here.
StyleCalls:
    .dbyt TEStylePaste - StyleCalls, TESetStyle - StyleCalls, TEReplaceStyle - StyleCalls
    .dbyt TEGetStyle - StyleCalls, TEGetStyleHandle - StyleCalls, TESetStyleHandle - StyleCalls

;; Gets the handle of a text's characters: the TEGetText trap. It isn't a copy.
;; In: 4(a7) = the <TextRecord>'s handle
;; Out: a7 = without the parameter, (a7) = the characters' handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TEGetText
    bsr.w BeginTrap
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

    ; A styled text has three blocks more.
    tst.w [TextRecord::SIZE,a3]
    bpl StylesDone
    movea.l [StyledText::STYLES,a3],a2
    movea.l [a2],a2
    movea.l [TextStyles::TABLE,a2],a0
    Trap DisposHandle
    movea.l [TextStyles::LINES,a2],a0
    Trap DisposHandle
    movea.l [StyledText::STYLES,a3],a0
    Trap DisposHandle
    StylesDone:
    movea.l a4,a0
    Trap DisposHandle
    moveq #4,d0
    bra.w TECalTextRoutine::Leave
.endproc

;; Draws a text in a rectangle, with a new line wherever one is full: the TextBox trap.
;; In: 4(a7) = where the lines are put, a word as <TextRecord::JUSTIFICATION>, 6(a7) = the rectangle's address, 10(a7) =
;;   how many characters, a long, 14(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TextBoxRoutine
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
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
    bra.w TECalTextRoutine::Leave
.endproc

;; Gives a text a copy of characters: the TESetText trap. The selection is an insertion point after them. Nothing is
;; drawn.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = how many characters, a long, 12(a7) = their address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TESetTextRoutine
    bsr.w BeginTrap
    move.l [a2]+,d0
    move.w d0,[TextRecord::START,a3]
    move.w d0,[TextRecord::END,a3]
    move.w d0,[TextRecord::LENGTH,a3]
    movea.l [TextRecord::TEXT,a3],a0
    move.l d0,-[a7]
    Trap HUnlock
    move.l [a7]+,d0
    movea.l [a2]+,a0
    movea.l [TextRecord::TEXT,a3],a1
    Trap PtrToXHand
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    bsr.w ResetStyles
    bsr.w FindAllLines
    EndCall:
    bra.w TEInsert::EndCall
.endproc

;; Leaves a styled text one run of one style, the port's. For another text, this does nothing.
;; In: a3 = the <TextRecord>
;; Out: d0-d2 = changed, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc ResetStyles
    tst.w [TextRecord::SIZE,a3]
    bpl Done
    movea.l [StyledText::STYLES,a3],a0
    moveq #ONE_RUN_BYTES,d0
    bsr.w ResizeTextHandle
    movea.l [a0],a0
    movea.l [TextStyles::TABLE,a0],a0
    moveq #STYLE_ENTRY_BYTES,d0
    bsr.w ResizeTextHandle
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    move.w [TextRecord::LENGTH,a3],d0
    bsr.w MakeOneRun
    Done:
    rts
.endproc

;; Changes a handle's size, while the text's characters aren't locked. Without room, the system stops with an error.
;; In: a0 = the handle, d0 = its new size, a long, a3 = the <TextRecord>
;; Out: d0 = changed
;; Keeps: d3-d7, a0, a2-a6
.proc ResizeTextHandle
    movem.l d0/a0,-[a7]
    movea.l [TextRecord::TEXT,a3],a0
    Trap HUnlock
    movem.l [a7]+,d0/a0
    Trap SetHandleSize
    bne NoMemory
    movem.l d0/a0,-[a7]
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    movem.l [a7]+,d0/a0
    rts
    NoMemory:
    Trap SysError
.endproc

;; Gives a styled text one run of one style, the port's.
;; In: d0 = the place where the run ends, a word, a0 = the text's <TextStyles>, a3 = the <TextRecord>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc MakeOneRun
    move.w #1,[a0] ; <TextStyles::RUNS>
    move.w #1,[TextStyles::STYLES,a0]
    lea [TextStyles::STARTS,a0],a1
    clr.l [a1]+ ; from the start, in style 0
    move.w d0,[a1]+
    move.w #-1,[a1]
    movea.l [TextStyles::TABLE,a0],a0
    movea.l [a0],a0
    move.w #1,[a0] ; <StyleEntry::COUNT>
    bsr.w MeasureFont
    move.w d0,[StyleEntry::ASCENT,a0]
    move.w d1,[StyleEntry::HEIGHT,a0]
    movea.l [TextRecord::PORT,a3],a1
    move.w [DrawingPort::FONT,a1],[StyleEntry::FONT,a0]
    move.w [DrawingPort::STYLE,a1],[StyleEntry::STYLE,a0]
    move.w [DrawingPort::TEXT_SIZE,a1],[StyleEntry::SIZE,a0]
    pea [StyleEntry::COLOR,a0]
    bsr.w GetTextColor
    rts
.endproc

;; Finds how high a line is in the port's font.
;; Out: d0 = the ascent, d1 = the height: all that <GetFontInfo> gives but the widest character, words, d2, a1 = changed
;; Keeps: d3-d7, a0, a2-a7
.proc MeasureFont
    move.l a0,-[a7]
    subq.w #FONT_INFO_BYTES,a7
    move.l a7,-[a7]
    Trap GetFontInfo

    move.w [a7]+,d0
    move.w d0,d1
    add.w [a7]+,d1
    addq.w #2,a7 ; the widest character
    add.w [a7]+,d1
    movea.l [a7]+,a0
    rts

.endproc

;; Breaks all of the text into lines.
;; In: a3 = the <TextRecord>, a4 = its handle
;; Out: a3 = the <TextRecord>, which can have moved
.proc FindAllLines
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
    bsr.w BeginTrap
    bsr FindAllLines

    ;; Ends a call whose only parameter is the record's handle.
    EndWithOne:
    moveq #4,d0

    ;; Ends a call that <BeginTextCall> began, and returns to its caller.
    ;; In: d0 = how many bytes of parameters to take off the stack, a word
    EndTextCall:
    movea.l [EditCall::RECORD,a6],a4
    bra EndWithRecord

    ;; The same for a call by <TEDispatch>, with the selector before the handle.
    EndStyleCall:
    movea.l [EditCall::RECORD_AFTER_SELECTOR,a6],a4
    EndWithRecord:
    movea.l [a4],a3
    move.w d0,d4
    movea.l [TextRecord::TEXT,a3],a0
    move.b [EditCall::TEXT_FLAGS,a6],d0
    Trap HSetState
    move.l [EditCall::CLIP,a6],-[a7]
    move.l [a7],-[a7]
    Trap SetClip
    Trap DisposRgn
    movea.l a4,a0
    move.b [EditCall::RECORD_FLAGS,a6],d0
    Trap HSetState

    ; The port gets its color, style and font back.
    pea [EditCall::COLOR,a6]
    bsr.w SetTextColor
    movea.l [TextRecord::PORT,a3],a0
    move.w [EditCall::SIZE,a6],[DrawingPort::TEXT_SIZE,a0]
    move.w [EditCall::STYLE,a6],[DrawingPort::STYLE,a0]
    move.w [EditCall::FONT,a6],[DrawingPort::FONT,a0]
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
    bsr.w BeginTrap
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

;; Makes a text without characters, in the port that is in use and with its font: the TENew trap. Without room, the
;; system stops with an error.
;; In: 4(a7) = the address of the rectangle that it is seen in, 8(a7) = the address of the one that it is laid out in
;; Out: a7 = without the parameters, (a7) = the <TextRecord>'s handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TENewRoutine
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    clr.l [NewTextCall::RESULT,a6]
    moveq #NEW_TEXT_BYTES,d0
    Trap NewHandle, CLEAR
    bne.w ResizeTextHandle::NoMemory
    movea.l a0,a4
    Trap HLock
    movea.l [a4],a3
    moveq #0,d0
    Trap NewHandle
    bne.w ResizeTextHandle::NoMemory
    move.l a0,[TextRecord::TEXT,a3]
    lea [a3],a0
    movea.l [NewTextCall::DESTINATION,a6],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    movea.l [NewTextCall::VIEW,a6],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    bsr.w MeasureFont
    move.w d0,[TextRecord::ASCENT,a3]
    move.w d1,[TextRecord::LINE_HEIGHT,a3]

    ; Font and style, and then mode and size.
    movea.l [a5],a2
    movea.l [a2],a2
    move.l a2,[TextRecord::PORT,a3]
    move.l [DrawingPort::FONT,a2],[TextRecord::FONT,a3]
    move.l [DrawingPort::TEXT_MODE,a2],[TextRecord::MODE,a3]
    move.l [WordBreakRoutine].w,[TextRecord::WORD_BREAK,a3]
    lea [ScrollWithMouse,pc],a0
    move.l a0,[TextRecord::CLICK_LOOP,a3]
    movea.l a4,a0
    Trap HUnlock
    move.l a4,[NewTextCall::RESULT,a6]
    moveq #4 + 4,d0
    bra.w TECalTextRoutine::Leave
.endproc

;; Makes a text without characters that can have several styles, in the port that is in use, whose style is its first
;; one: the TEStyleNew trap. Without room, the system stops with an error.
;; In: 4(a7) = the address of the rectangle that it is seen in, 8(a7) = the address of the one that it is laid out in
;; Out: a7 = without the parameters, (a7) = the <TextRecord>'s handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TEStyleNew
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    clr.l [NewTextCall::RESULT,a6]
    moveq #NEW_TEXT_BYTES,d0
    Trap NewHandle, CLEAR
    bne.w ResizeTextHandle::NoMemory
    movea.l a0,a4
    Trap HLock
    movea.l [a4],a3
    moveq #0,d0
    Trap NewHandle
    bne.w ResizeTextHandle::NoMemory
    move.l a0,[TextRecord::TEXT,a3]
    lea [a3],a0
    movea.l [NewTextCall::DESTINATION,a6],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    movea.l [NewTextCall::VIEW,a6],a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+

    ; -1 for the size says that it has styles: room for a run and the end, one style, and no lines.
    move.w #-1,[TextRecord::SIZE,a3]
    moveq #ONE_RUN_BYTES,d0
    bsr.w NewTextHandle
    move.l a0,[StyledText::STYLES,a3]
    moveq #STYLE_ENTRY_BYTES,d0
    bsr.w NewTextHandle
    movea.l [StyledText::STYLES,a3],a2
    movea.l [a2],a2
    move.l a0,[TextStyles::TABLE,a2]
    moveq #0,d0
    bsr.w NewTextHandle
    movea.l a0,a1
    movea.l [StyledText::STYLES,a3],a0
    movea.l [a0],a0
    move.l a1,[TextStyles::LINES,a0]
    movea.l [a5],a1
    movea.l [a1],a1
    move.l a1,[TextRecord::PORT,a3]
    move.w [DrawingPort::TEXT_MODE,a1],[TextRecord::MODE,a3]
    moveq #1,d0 ; the run ends one after the text
    bsr.w MakeOneRun
    move.w #-1,[TextRecord::ASCENT,a3]
    move.w #-1,[TextRecord::LINE_HEIGHT,a3]
    move.l [WordBreakRoutine].w,[TextRecord::WORD_BREAK,a3]
    lea [ScrollWithMouse,pc],a0
    move.l a0,[TextRecord::CLICK_LOOP,a3]
    movea.l [TextRecord::TEXT,a3],a0
    Trap HUnlock
    movea.l a4,a0
    Trap HUnlock
    move.l a4,[NewTextCall::RESULT,a6]
    moveq #4 + 4,d0
    bra.w TECalTextRoutine::Leave
.endproc

;; Makes a block, while the text's record and its characters aren't locked. Without room, the system stops with an
;; error.
;; In: d0 = its size, a long, a3 = the <TextRecord>, a4 = its handle
;; Out: a0 = the block's handle, a3 = the <TextRecord>, which can have moved
;; Keeps: d3-d7, a2, a4-a7
.proc NewTextHandle
    move.l d0,-[a7]
    movea.l [TextRecord::TEXT,a3],a0
    Trap HUnlock
    movea.l a4,a0
    Trap HUnlock
    move.l [a7]+,d0
    Trap NewHandle
    bne.w ResizeTextHandle::NoMemory
    move.l a0,-[a7]
    movea.l a4,a0
    Trap HLock
    movea.l [a4],a3
    movea.l [TextRecord::TEXT,a3],a0
    Trap HLock
    movea.l [a7]+,a0
    rts
.endproc

;; Draws the lines of a text that a rectangle touches: the TEUpdate trap.
;; In: 4(a7) = the <TextRecord>'s handle, 8(a7) = the rectangle's address
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc TEUpdateRoutine
    bsr.w BeginTrap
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
    bsr.w BeginTrap
    move.l [EditCall::PARAMETERS + 2,a6],[TextRecord::MOUSE,a3]
    bsr.w FindPlace
    bsr.w HideCaret

    ; A second click soon after the last one at the same place selects words. The highest bit of D5 says so.
    subq.w #4,a7
    Trap TickCount
    move.l [a7]+,d0
    sub.l [TextRecord::CLICK_TICKS,a3],d0
    cmp.l [DoubleTime].w,d0
    sle d5
    cmp.w [TextRecord::CLICK_PLACE,a3],d6
    seq d1
    and.b d1,d5
    ror.l #8,d5
    move.w d6,[TextRecord::CLICK_PLACE,a3]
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
    subq.w #4,a7
    Trap TickCount
    move.l [a7]+,[TextRecord::CLICK_TICKS,a3]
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
