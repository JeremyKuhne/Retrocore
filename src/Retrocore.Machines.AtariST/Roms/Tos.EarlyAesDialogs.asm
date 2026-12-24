; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE AES'S DIALOGS
;;
;; What runs a dialog for the user, and the alerts, which are dialogs that are made from a text. Tos.AesDialogs.asm has
;; the later versions'. Tos.asm describes the system as a whole.

;; Takes one bracketed part of an alert's text to pieces, which are separated by `|`, and puts them into the objects'
;; texts. A `]` or `|` in a piece is written twice. From TOS 1.02 on, a piece has at most 31 characters, and the rest of
;; a longer one is left out. Within that rest, a doubled `|` also ends the piece and a doubled `]` the whole part, and
;; what comes next starts with the second one. TOS 1.00 has no limit, so a longer piece runs over the text
;; behind it.
;; In: a7 = the stack, with the return address, the alert's tree, the alert's text, the first object for the pieces, a
;;   word, the address of the place behind the `[`, a word that is moved on to the place behind the `]`, and the
;;   addresses for the number of the pieces and for the length of the longest
;; Out: d0 = the last piece's length or the longest one's so far, whichever is larger
;; Uses: d1-d2, a0-a2
.proc ParseAlertPart
    .enum Frame
        NEXT_CHARACTER = -6
        PIECE = -4
        TREE = 8
        TEXT = $C
        FIRST_OBJECT = $10
        PLACE = $12
        COUNT = $16
        LONGEST = $1A
    .endenum
    ; D3: the character. D4: the longest. D5: the length. D6: the place. D7: the count.
    link a6,#-6
    movem.l d2-d7,-[a7]
    clr.w d4
    move.w d4,d7
    movea.l [Frame::PLACE,a6],a0
    move.w [a0],d6
    clr.b d3
    bra.w TestIfPartEnds
    NextPiece:
    ; The number of pieces isn't limited, so a text with too many changes the texts of the objects behind the tree.
    move.w d7,d0
    add.w [Frame::FIRST_OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::DETAILS,d0
    movea.l d0,a0
    move.l [a0],[Frame::PIECE,a6]
    clr.w d5
    NextCharacter:
    movea.w d6,a0
    adda.l [Frame::TEXT,a6],a0
    move.b [a0],d3
    .if TOS_VERSION >= $102
    cmp.w #31,d5
    blt TakeCharacter

    ; The piece is full, so its rest is skipped.
    movea.w d5,a0
    adda.l [Frame::PIECE,a6],a0
    clr.b [a0]
    clr.b d3
    bra SkipMore
    SkipCharacter:
    movea.w d6,a0
    adda.l [Frame::TEXT,a6],a0
    move.b [a0],d3
    cmp.b #']',d3
    beq Skipped
    cmp.b #'|',d3
    beq Skipped
    addq.w #1,d6
    bra SkipMore
    bra SkipMore
    Skipped:
    bra TakeCharacter
    SkipMore:
    bra SkipCharacter
    .endif
    TakeCharacter:
    addq.w #1,d6
    movea.l [Frame::TEXT,a6],a0
    movea.w d6,a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::NEXT_CHARACTER,a6]
    cmp.b #']',d3
    beq TestIfDoubled
    cmp.b #'|',d3
    bne PutCharacter
    TestIfDoubled:
    move.b d3,d0
    ext.w d0
    cmp.w [Frame::NEXT_CHARACTER,a6],d0
    bne EndPiece
    .if TOS_VERSION >= $102
    cmp.w #31,d5
    bge EndFullPiece
    .endif
    addq.w #1,d6
    .if TOS_VERSION >= $102
    bra DoubledDone
    EndFullPiece:
    clr.b d3
    .endif
    DoubledDone:
    bra PutCharacter
    EndPiece:
    move.b d3,d0
    ext.w d0
    move.w d0,[Frame::NEXT_CHARACTER,a6]
    clr.b d3
    PutCharacter:
    movea.w d5,a0
    adda.l [Frame::PIECE,a6],a0
    move.b d3,[a0]
    addq.w #1,d5
    tst.b d3
    .if TOS_VERSION < $102
    bne NextCharacter
    .else
    bne.w NextCharacter
    .endif
    move.w [Frame::NEXT_CHARACTER,a6],d0
    move.b d0,d3
    move.w d4,[a7]
    move.w d5,-[a7]
    subq.w #1,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d4
    addq.w #1,d7
    TestIfPartEnds:
    cmp.b #']',d3
    bne.w NextPiece
    movea.l [Frame::PLACE,a6],a0
    move.w d6,[a0]
    movea.l [Frame::COUNT,a6],a0
    move.w d7,[a0]
    movea.l [Frame::LONGEST,a6],a0
    move.w d4,[a0]
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Puts an alert's text into the objects of its tree.
;; In: a7 = the stack, with the return address, the tree, the text, and the addresses for five words: the icon's number,
;;   the number of lines, the longest line's length, the number of buttons, and the width of the buttons, 1 more than
;;   the longest one's text
;; Uses: d0-d2, a0-a2
.proc ParseAlert
    .enum Frame
        LOCALS = -2
        PLACE = -2
        TREE = 8
        TEXT = $C
        ICON = $10
        LINES = $14
        LINE_WIDTH = $18
        BUTTONS = $1C
        BUTTON_WIDTH = $20
    .endenum
    ; D7: the text.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l [Frame::TREE,a6],d7

    ; The icon is one digit, and the lines' text starts at the fifth character.
    movea.l #1,a0
    movea.l [Frame::TEXT,a6],a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    add.w #-$30,d0
    movea.l [Frame::ICON,a6],a1
    move.w d0,[a1]
    move.w #4,[Frame::PLACE,a6]
    move.l [Frame::LINE_WIDTH,a6],[a7]
    move.l [Frame::LINES,a6],-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PLACE,[a7]
    move.w #2,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l d7,-[a7]
    CallGem ParseAlertPart
    adda.l #18,a7
    addq.w #1,[Frame::PLACE,a6]
    move.l [Frame::BUTTON_WIDTH,a6],[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PLACE,[a7]
    move.w #7,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l d7,-[a7]
    CallGem ParseAlertPart
    adda.l #18,a7
    movea.l [Frame::BUTTON_WIDTH,a6],a0
    addq.w #1,[a0]
    ReturnGem SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Gives an alert's objects their places: the icon at the left, the lines beside it, and the buttons in the middle
;; below. All is in characters, which <FixObject> later makes dots, with dots in the high byte.
;; In: a7 = the stack, with the return address, the tree, and five words: whether there is an icon, the number of lines,
;;   the longest line's length, the number of buttons, and the width of a button
;; Uses: d0-d2, a0-a2
.proc LayOutAlert
    .enum Frame
        LOCALS = -$20
        LINE = -$20
        BUTTON = -$18
        ICON = -$10
        ALL = -8
        TREE = 8
        HAS_ICON = $C
        LINES = $E
        LINE_WIDTH = $10
        BUTTONS = $12
        BUTTON_WIDTH = $14
    .endenum
    ; D7: the tree. D6: a width, and then the number of the object among its kind.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w #1,[a7]
    move.w [AlertMarginWidth],-[a7]
    addq.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a6,-[a7]
    subq.l #-Frame::ALL,[a7]
    CallGem MakeRectangle
    adda.l #10,a7

    ; The lines start at the fourth column, or behind the icon, and <AlertMarginHeight> below the top: a row, or 1 dot
    ; in the low resolution.
    move.w #1,[a7]
    move.w [Frame::LINE_WIDTH,a6],-[a7]
    move.w [AlertMarginHeight],-[a7]
    move.w #3,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LINE,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    tst.w [Frame::HAS_ICON,a6]
    beq PlaceButtons
    move.w #4,[a7]
    move.w #4,-[a7]
    move.w #1,-[a7]
    move.w [AlertMarginWidth],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::ICON,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.w [Frame::ICON + Rectangle::WIDTH,a6],d0
    add.w [AlertMarginWidth],d0
    add.w d0,[Frame::ALL + Rectangle::WIDTH,a6]
    move.w [Frame::ICON + Rectangle::HEIGHT,a6],d0
    addq.w #1,d0
    move.w d0,[Frame::ALL + Rectangle::HEIGHT,a6]
    move.w [Frame::ICON + Rectangle::WIDTH,a6],d0
    add.w [Frame::ICON,a6],d0
    add.w [AlertMarginWidth],d0
    move.w d0,[Frame::LINE,a6]
    PlaceButtons:
    move.w [Frame::LINE + Rectangle::WIDTH,a6],d0
    add.w [AlertGap],d0
    add.w d0,[Frame::ALL + Rectangle::WIDTH,a6]
    move.w [Frame::LINES,a6],[a7]
    move.w [AlertMarginHeight],d0
    add.w d0,[a7]
    move.w [Frame::ALL + Rectangle::HEIGHT,a6],-[a7]
    move.w [AlertMarginHeight],d0
    add.w d0,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Frame::ALL + Rectangle::HEIGHT,a6]
    move.w [Frame::ALL + Rectangle::WIDTH,a6],d6
    move.w [Frame::BUTTONS,a6],d0
    muls [Frame::BUTTON_WIDTH,a6],d0
    sub.w d0,d6
    move.w [Frame::BUTTONS,a6],d0
    subq.w #1,d0
    asl.w #1,d0
    sub.w d0,d6
    ext.l d6
    divs #2,d6
    move.w #1,[a7]
    move.w [Frame::BUTTON_WIDTH,a6],-[a7]
    move.w [Frame::ALL + Rectangle::HEIGHT,a6],-[a7]
    move.w [AlertHalfRow],d0
    or.w d0,[a7]
    move.w d6,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTON,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    addq.w #1,[Frame::ALL + Rectangle::HEIGHT,a6]
    move.w [AlertHalfRow],d0
    asl.w #1,d0
    add.w [AlertMarginHeight],d0
    or.w d0,[Frame::ALL + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    subq.l #-Frame::ALL,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7

    ; No object belongs to another until it is added.
    clr.w d6
    bra TestIfCleared
    ClearObject:
    move.w #6,[a7]
    move.l #NoLinks,-[a7]
    move.l d7,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.w #1,d6
    TestIfCleared:
    cmp.w #$A,d6
    blt ClearObject
    tst.w [Frame::HAS_ICON,a6]
    beq PlaceLines
    move.l a6,[a7]
    addi.l #Frame::ICON,[a7]
    move.w #1,-[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    PlaceLines:
    clr.w d6
    bra TestLine
    PlaceLine:
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.w d6,-[a7]
    addq.w #2,[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    addq.w #1,[Frame::LINE + 2,a6]
    move.w d6,[a7]
    addq.w #2,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    addq.w #1,d6
    TestLine:
    cmp.w [Frame::LINES,a6],d6
    blt PlaceLine
    clr.w d6
    bra TestButton
    PlaceButton:
    movea.l d7,a0
    move.w d6,d1
    addq.w #7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w #ObjectFlag::SELECTABLE | ObjectFlag::ENDS_DIALOG,[a0]
    movea.l d7,a0
    move.w d6,d1
    addq.w #7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    move.l a6,[a7]
    addi.l #Frame::BUTTON,[a7]
    move.w d6,-[a7]
    addq.w #7,[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    move.w [Frame::BUTTON_WIDTH,a6],d0
    addq.w #2,d0
    add.w d0,[Frame::BUTTON,a6]
    move.w d6,[a7]
    addq.w #7,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    addq.w #1,d6
    TestButton:
    cmp.w [Frame::BUTTONS,a6],d6
    blt PlaceButton
    move.w [Frame::ALL + Rectangle::WIDTH,a6],[a7]
    move.w [Frame::BUTTON,a6],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Frame::ALL + Rectangle::WIDTH,a6]

    ; The last button is the tree's last object.
    movea.l d7,a0
    move.w [Frame::BUTTONS,a6],d1
    addq.w #6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w #ObjectFlag::SELECTABLE | ObjectFlag::ENDS_DIALOG | ObjectFlag::IS_LAST,[a0]
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.else

;; Gives an alert's objects their places: the icon at the left, the lines beside it, and the buttons in the middle
;; below. All is in characters, which <FixObject> later makes dots, with dots in the high byte.
;; In: a7 = the stack, with the return address, the tree, and five words: whether there is an icon, the number of lines,
;;   the longest line's length, the number of buttons, and the width of a button
;; Uses: d0-d2, a0-a2
.proc LayOutAlert
    .enum Frame
        LOCALS = -$24
        ICON_HEIGHT = -$24
        ICON_WIDTH = -$22
        LINE = -$20
        BUTTON = -$18
        ICON = -$10
        ALL = -8
        TREE = 8
        HAS_ICON = $C
        LINES = $E
        LINE_WIDTH = $10
        BUTTONS = $12
        BUTTON_WIDTH = $14
    .endenum
    ; D7: the tree. D6: a width, and then the number of the object among its kind. D5: the number of lines, but at least
    ; 1.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w #4,[Frame::ICON_WIDTH,a6]
    move.w #4,[Frame::ICON_HEIGHT,a6]

    ; The width is that of the buttons with 2 characters between them, or that of the lines, whichever is larger.
    move.w [Frame::BUTTON_WIDTH,a6],d6
    muls [Frame::BUTTONS,a6],d6
    move.w [Frame::BUTTONS,a6],d0
    subq.w #1,d0
    asl.w #1,d0
    add.w d0,d6
    move.w [Frame::LINE_WIDTH,a6],[a7]
    move.w d6,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d6
    move.w #1,[a7]
    move.w [Frame::LINES,a6],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d5
    move.w d5,[a7]
    move.w d6,-[a7]
    addq.w #2,[a7]
    clr.l -[a7]
    move.l a6,-[a7]
    subq.l #-Frame::ALL,[a7]
    CallGem MakeRectangle
    adda.l #10,a7

    ; The lines start at the third column, or behind the icon, and 3 dots below the top.
    move.w #1,[a7]
    move.w [Frame::LINE_WIDTH,a6],-[a7]
    move.l #2 << 16 | 3 << 8,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LINE,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    tst.w [Frame::HAS_ICON,a6]
    beq PlaceButtons
    move.w [Frame::ICON_HEIGHT,a6],[a7]
    move.w [Frame::ICON_WIDTH,a6],-[a7]
    move.l #1 << 16 | 1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::ICON,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.w [Frame::ICON_WIDTH,a6],d0
    addq.w #1,d0
    add.w d0,[Frame::ALL + 4,a6]
    move.w [Frame::ICON_HEIGHT,a6],[a7]
    addq.w #1,[a7]
    move.w [Frame::ALL + 6,a6],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Frame::ALL + 6,a6]
    move.w [Frame::ICON_WIDTH,a6],d0
    add.w d0,[Frame::LINE,a6]
    PlaceButtons:
    addq.w #3,[Frame::ALL + 6,a6]

    ; The first button's column has the row of buttons in the middle.
    move.w [Frame::ALL + 4,a6],d6
    move.w [Frame::BUTTONS,a6],d0
    subq.w #1,d0
    asl.w #1,d0
    sub.w d0,d6
    move.w [Frame::BUTTON_WIDTH,a6],d0
    muls [Frame::BUTTONS,a6],d0
    sub.w d0,d6
    ext.l d6
    divs #2,d6
    move.w #1,[a7]
    move.w [Frame::BUTTON_WIDTH,a6],-[a7]
    move.w [Frame::ALL + 6,a6],-[a7]
    subq.w #2,[a7]
    move.w d6,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTON,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    subq.w #1,[Frame::ALL + 6,a6]

    ; Half a character more goes below the buttons.
    move.w [LetterHeight],d0
    ext.l d0
    divs #2,d0
    asl.w #8,d0
    add.w d0,[Frame::ALL + 6,a6]
    move.l a6,[a7]
    subq.l #-Frame::ALL,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7

    ; No object belongs to another until it is added.
    clr.w d6
    bra TestIfCleared
    ClearObject:
    move.w #6,[a7]
    move.l #NoLinks,-[a7]
    move.l d7,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.w #1,d6
    TestIfCleared:
    cmp.w #10,d6
    blt ClearObject
    tst.w [Frame::HAS_ICON,a6]
    beq PlaceLines
    move.l a6,[a7]
    addi.l #Frame::ICON,[a7]
    move.w #1,-[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    PlaceLines:
    clr.w d6
    bra TestLine
    PlaceLine:
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.w d6,-[a7]
    addq.w #2,[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    addq.w #1,[Frame::LINE + 2,a6]
    move.w d6,[a7]
    addq.w #2,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    addq.w #1,d6
    TestLine:
    cmp.w [Frame::LINES,a6],d6
    blt PlaceLine
    clr.w d6
    bra TestButton
    PlaceButton:
    movea.l d7,a0
    move.w d6,d1
    addq.w #7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w #ObjectFlag::SELECTABLE | ObjectFlag::ENDS_DIALOG,[a0]
    movea.l d7,a0
    move.w d6,d1
    addq.w #7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    move.l a6,[a7]
    addi.l #Frame::BUTTON,[a7]
    move.w d6,-[a7]
    addq.w #7,[a7]
    move.l d7,-[a7]
    CallGem SetObjectPlace
    addq.l #6,a7
    move.w [Frame::BUTTON_WIDTH,a6],d0
    addq.w #2,d0
    add.w d0,[Frame::BUTTON,a6]
    move.w d6,[a7]
    addq.w #7,[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7
    addq.w #1,d6
    TestButton:
    cmp.w [Frame::BUTTONS,a6],d6
    blt PlaceButton

    ; The last button is the tree's last object.
    movea.l d7,a0
    move.w [Frame::BUTTONS,a6],d1
    addq.w #6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w #ObjectFlag::SELECTABLE | ObjectFlag::ENDS_DIALOG | ObjectFlag::IS_LAST,[a0]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.endif

.if TOS_VERSION < $102

;; Shows an alert and waits for a button: the AES's `form_alert`.
;;
;; It shows it with nothing else on the screen changing: <LockScreen> keeps the other processes from drawing, and what
;; is under it is kept in the memory for the menus.
;; In: a7 = the stack, with the return address, the number of the default button from 1 on, or 0 for none, a word, and
;;   the text
;; Out: d0 = the number of the button that was chosen, a word
;; Uses: d1-d2, a0-a2
.proc ShowAlert
    .enum Frame
        LOCALS = -$24
        WAS_HIDDEN = -$24
        OLD_CLIP = -$22
        AREA = -$1A
        FOUND = -$12
        TREE = -$E
        BUTTON_WIDTH = -$A
        BUTTONS = -8
        LINE_WIDTH = -6
        LINES = -4
        ICON = -2
        DEFAULT = 8
        TEXT = $A
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l a6,[a7]
    addi.l #Frame::TREE,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7

    ; The pointer becomes the arrow, and shows while the alert does.
    move.l [ArrowShape],[a7]
    CallGem SetMouseShape
    tst.w [MouseHides]
    beq IsShown
    move.w #1,[Frame::WAS_HIDDEN,a6]
    CallGem ShowMouse
    bra HasPointer
    IsShown:
    clr.w [Frame::WAS_HIDDEN,a6]
    HasPointer:
    ; The distances, in characters or, with the high byte, in dots.
    move.w [LetterHeight],d0
    ext.l d0
    divs #2,d0
    move.w d0,[AlertHalfRow]
    move.w [AlertHalfRow],d0
    asl.w #8,d0
    move.w d0,[AlertHalfRow]
    cmpi.w #320,[GemScreenWidth]
    beq IsLowResolution
    move.w #2,[AlertMarginWidth]
    move.w #2,[AlertGap]
    move.w #1,[AlertMarginHeight]
    movea.l [Frame::TREE,a6],a0
    adda.l #ScreenObject::STATE,a0
    move.w #ObjectState::OUTLINED,[a0]
    bra UseText
    IsLowResolution:
    move.w [LetterWidth],d0
    ext.l d0
    divs #2,d0
    move.w d0,[AlertMarginWidth]
    move.w [AlertMarginWidth],d0
    asl.w #8,d0
    move.w d0,[AlertMarginWidth]
    clr.w [AlertGap]
    move.w #$100,[AlertMarginHeight]
    movea.l [Frame::TREE,a6],a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    UseText:
    move.l a6,[a7]
    addi.l #Frame::BUTTON_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LINE_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LINES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::ICON,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ParseAlert
    adda.l #24,a7
    move.w [Frame::BUTTON_WIDTH,a6],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::LINE_WIDTH,a6],-[a7]
    move.w [Frame::LINES,a6],-[a7]
    tst.w [Frame::ICON,a6]
    bne HasIcon
    clr.w -[a7]
    bra LayOut
    HasIcon:
    move.w #1,-[a7]
    LayOut:
    move.l [Frame::TREE,a6],-[a7]
    CallGem LayOutAlert
    adda.l #12,a7
    tst.w [Frame::DEFAULT,a6]
    beq TestIcon
    move.w [Frame::DEFAULT,a6],d0
    addq.w #6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    addq.l #ScreenObject::FLAGS,d0
    move.l d0,[Frame::FOUND,a6]
    movea.l [Frame::FOUND,a6],a0
    move.w [a0],d0
    or.w #ObjectFlag::IS_DEFAULT,d0
    movea.l [Frame::FOUND,a6],a1
    move.w d0,[a1]
    TestIcon:
    tst.w [Frame::ICON,a6]
    beq FixObjects
    move.l a6,[a7]
    addi.l #Frame::FOUND,[a7]
    move.w [Frame::ICON,a6],-[a7]
    subq.w #1,[a7]

    ; The icons are the resource's first pictures.
    move.w #PICTURE_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::TREE,a6],a0
    adda.l #1 * ScreenObject::SIZE + ScreenObject::DETAILS,a0
    move.l [Frame::FOUND,a6],[a0]
    FixObjects:
    clr.w d7
    bra TestIfFixed
    FixNext:
    move.w d7,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FixObject
    addq.l #4,a7
    addq.w #1,d7
    TestIfFixed:
    cmp.w #$A,d7
    blt FixNext
    movea.l [Frame::TREE,a6],a0

    ; The icon's size is that of its picture whatever the characters' size.
    adda.l #1 * ScreenObject::SIZE + ScreenObject::WIDTH,a0
    move.w #32,[a0]
    movea.l [Frame::TREE,a6],a0
    adda.l #1 * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w #32,[a0]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.w #1,[a7]
    CallGem LockScreen
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SaveUnderDialog
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.w #8,[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    clr.w [a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialog
    addq.l #4,a7

    ; The button's object. A double click's bit would stay in it, but the buttons don't have
    ; <ObjectFlag::ENDS_ON_PRESS>.
    move.w d0,d7
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem RestoreUnderDialog
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    clr.w [a7]
    CallGem LockScreen
    tst.w [Frame::WAS_HIDDEN,a6]
    beq IsShownAgain
    CallGem HideMouse
    IsShownAgain:
    move.w d7,d0
    subq.w #6,d0
    ReturnGem SAVED_D7
.endproc

.else

;; Shows an alert and waits for a button: the AES's `form_alert`.
;;
;; It shows it with nothing else on the screen changing: <LockScreen> keeps the other processes from drawing, and what
;; is under it is kept in the memory for the menus.
;; In: a7 = the stack, with the return address, the number of the default button from 1 on, or 0 for none, a word, and
;;   the text
;; Out: d0 = the number of the button that was chosen, a word
;; Uses: d1-d2, a0-a2
.proc ShowAlert
    .enum Frame
        LOCALS = -$24
        OLD_CLIP = -$22
        AREA = -$1A
        FOUND = -$12
        TREE = -$E
        BUTTON_WIDTH = -$A
        BUTTONS = -8
        LINE_WIDTH = -6
        LINES = -4
        ICON = -2
        DEFAULT = 8
        TEXT = $A
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l a6,[a7]
    addi.l #Frame::TREE,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::TREE,a6],a0
    adda.l #ScreenObject::STATE,a0
    move.w #ObjectState::OUTLINED,[a0]
    move.l a6,[a7]
    addi.l #Frame::BUTTON_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LINE_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LINES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::ICON,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ParseAlert
    adda.l #24,a7
    move.w [Frame::BUTTON_WIDTH,a6],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::LINE_WIDTH,a6],-[a7]
    move.w [Frame::LINES,a6],-[a7]
    tst.w [Frame::ICON,a6]
    bne HasIcon
    clr.w -[a7]
    bra LayOut
    HasIcon:
    move.w #1,-[a7]
    LayOut:
    move.l [Frame::TREE,a6],-[a7]
    CallGem LayOutAlert
    adda.l #12,a7
    tst.w [Frame::DEFAULT,a6]
    beq TestIcon
    move.w [Frame::DEFAULT,a6],d0
    addq.w #6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    addq.l #ScreenObject::FLAGS,d0
    move.l d0,[Frame::FOUND,a6]
    movea.l [Frame::FOUND,a6],a0
    move.w [a0],d0
    or.w #ObjectFlag::IS_DEFAULT,d0
    movea.l [Frame::FOUND,a6],a1
    move.w d0,[a1]
    TestIcon:
    tst.w [Frame::ICON,a6]
    beq FixObjects
    move.l a6,[a7]
    addi.l #Frame::FOUND,[a7]
    move.w [Frame::ICON,a6],-[a7]
    subq.w #1,[a7]

    ; The icons are the resource's first pictures.
    move.w #PICTURE_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::TREE,a6],a0
    adda.l #1 * ScreenObject::SIZE + ScreenObject::DETAILS,a0
    move.l [Frame::FOUND,a6],[a0]
    FixObjects:
    clr.w d7
    bra TestIfFixed
    FixNext:
    move.w d7,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FixObject
    addq.l #4,a7
    addq.w #1,d7
    TestIfFixed:
    cmp.w #10,d7
    blt FixNext
    movea.l [Frame::TREE,a6],a0

    ; The icon's size is that of its picture whatever the characters' size.
    adda.l #1 * ScreenObject::SIZE + ScreenObject::WIDTH,a0
    move.w #32,[a0]
    movea.l [Frame::TREE,a6],a0
    adda.l #1 * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w #32,[a0]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.w #1,[a7]
    CallGem LockScreen
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SaveUnderDialog
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.w #8,[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    move.w #1,[a7]
    CallGem TakePointer
    clr.w [a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialog
    addq.l #4,a7

    ; The button's object. A double click's bit would stay in it, but the buttons don't have
    ; <ObjectFlag::ENDS_ON_PRESS>.
    move.w d0,d7
    clr.w [a7]
    CallGem TakePointer
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem RestoreUnderDialog
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    clr.w [a7]
    CallGem LockScreen
    move.w d7,d0
    subq.w #6,d0
    ReturnGem SAVED_D7
.endproc

.endif

;; Gives the process that runs the mouse and the keyboard alone, and switches the menu off, or ends that. It does
;; nothing more when it is called again before the end.
;;
;; Taking it also takes the screen, as <LockScreen> does, until the end.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the mouse
;; Uses: d0-d2, a0-a2
.proc TakeMouse
    .enum Frame
        TAKES_IT = 8
    .endenum
    link a6,#-4
    tst.w [Frame::TAKES_IT,a6]
    beq GiveBack
    move.w #1,[a7]
    CallGem LockScreen
    tst.w [DialogDepth]
    bne CountIt
    move.l [MenuTree],[MenuBefore]
    clr.l [MenuTree]
    move.l #OwnedAreaBefore,[a7]
    CallGem GetMouseArea
    move.l #KeyboardOwnerBefore,[a7]
    move.l #OwnedArea,-[a7]
    CallGem GetInputOwners
    addq.l #4,a7
    move.l #ScreenArea,[a7]
    move.l [CurrentProcess],-[a7]
    CallGem GiveMouse
    addq.l #4,a7
    CountIt:
    addq.w #1,[DialogDepth]
    bra Return
    GiveBack:
    subq.w #1,[DialogDepth]
    tst.w [DialogDepth]
    bne Unlock
    move.l #OwnedAreaBefore,[a7]
    move.l [KeyboardOwnerBefore],-[a7]
    CallGem GiveMouse
    addq.l #4,a7
    move.l [MenuBefore],[MenuTree]
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    Return:
    ReturnGem 0
.endproc

;; Finds another object in a dialog: the next field that can be typed in, the one before, or the default button.
;; In: a7 = the stack, with the return address, the tree, the object to start from, a word, and what to find, a word: 0
;;   for the next field, 1 for the one before and 2 for the default button
;; Out: d0 = the object, or the one to start from when there is no other, a word
;; Uses: d1-d2, a0-a2
.proc FindFlaggedObject
    .enum Frame
        TREE = 8
        START = $C
        WHAT = $E
    .endenum
    link a6,#-2
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    clr.w d6
    moveq #ObjectFlag::EDITABLE,d5
    moveq #1,d3
    move.w [Frame::WHAT,a6],d0
    bra ChooseWhat
    GoBack:
    moveq #-1,d3
    UseStep:
    move.w d3,d6
    add.w [Frame::START,a6],d6
    bra Chosen
    FindDefault:
    moveq #ObjectFlag::IS_DEFAULT,d5
    bra Chosen
    ChooseWhat:
    tst.w d0
    beq UseStep
    cmp.w #1,d0
    beq GoBack
    cmp.w #2,d0
    beq FindDefault
    Chosen:
    bra TestIfDone
    TestObject:
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w [a0],d4
    move.w d4,d0
    and.w d5,d0
    beq TestIfLast
    move.w d6,d0
    bra Return
    TestIfLast:
    btst #5,d4
    beq Step
    moveq #-1,d6
    bra TestIfDone
    Step:
    add.w d3,d6
    TestIfDone:
    tst.w d6
    bge TestObject
    move.w [Frame::START,a6],d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells which field of a dialog to type in first: the given one, or for 0 the tree's first.
;; In: a7 = the stack, with the return address, the tree, and the field or 0, a word
;; Out: d0 = the field, or 0 when there is none, a word
;; Uses: d1-d2, a0-a2
.proc FindField
    .enum Frame
        TREE = 8
        FROM = $C
    .endenum
    link a6,#-4

    ; Another object is given, or 0 for the first field.
    tst.w [Frame::FROM,a6]
    bne TellField
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindFlaggedObject
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.w d0,[Frame::FROM,a6]
    TellField:
    move.w [Frame::FROM,a6],d0
    ReturnGem 0
.endproc

;; Handles a dialog's own keys: the AES's `form_keybd`.
;;
;; Return and Enter stand for a click on the default button, and Tab and the arrow keys go to another field.
;; In: a7 = the stack, with the return address, the tree, the field that is typed in, a word, the address of the key,
;;   and the address for the object to go to
;; Out: d0 = 0 when the key ends the dialog, and otherwise 1, a word. A key that was handled is set to 0.
;; Uses: d1-d2, a0-a2
.proc HandleDialogKey
    .enum Frame
        WANTED = -2
        TREE = 8
        OBJECT = $C
        KEY = $E
        NEXT = $12
    .endenum
    link a6,#-6
    move.w #-1,[Frame::WANTED,a6]
    movea.l [Frame::KEY,a6],a0
    move.w [a0],d0
    bra LookUpKey
    WantDefault:
    clr.w [Frame::OBJECT,a6]
    move.w #2,[Frame::WANTED,a6]
    bra FindIt
    WantBefore:
    move.w #1,[Frame::WANTED,a6]
    bra FindIt
    WantNext:
    clr.w [Frame::WANTED,a6]
    bra FindIt
    LookUpKey:
    ext.l d0
    movea.l #DialogKeys,a0
    moveq #6,d1
    NextKey:
    cmp.l [a0]+,d0
    dbeq d1,NextKey
    movea.l [6 * 4,a0],a0
    jmp [a0]
    FindIt:
    cmpi.w #-1,[Frame::WANTED,a6]
    beq GoOn
    movea.l [Frame::KEY,a6],a0
    clr.w [a0]
    move.w [Frame::WANTED,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindFlaggedObject
    addq.l #6,a7
    move.w d0,-[a7]
    movea.l [Frame::NEXT,a6],a0
    move.w [a7]+,[a0]
    cmpi.w #2,[Frame::WANTED,a6]
    bne GoOn
    movea.l [Frame::NEXT,a6],a0
    tst.w [a0]
    beq GoOn

    ; The default button is shown as selected.
    move.w #1,[a7]
    movea.l #ScreenObject::STATE,a0
    movea.l [Frame::NEXT,a6],a1
    move.w [a1],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    move.w [0,a0,d1.l],-[a7]
    ori.w #ObjectState::SELECTED,[a7]
    movea.l [Frame::NEXT,a6],a0
    move.w [a0],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    clr.w d0
    bra Return
    GoOn:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.if TOS_VERSION < $102

;; Handles a click on an object of a dialog: the AES's `form_button`.
;;
;; Only an object that can be selected and isn't disabled changes its state. With <ObjectFlag::ONE_OF_GROUP> it becomes
;; selected, and the others of its group no longer are. Without, the mouse is followed until the button is let go, and
;; the state changes when the mouse is in the object then.
;; In: a7 = the stack, with the return address, the tree, the object, the number of clicks, two words, and the address
;;   for the object: that to type in next or that ended the dialog, in which case bit 15 tells a double click on an
;;   object with <ObjectFlag::ENDS_ON_PRESS>. 0 stands for an object that can't be typed in.
;; Out: d0 = 0 when the click ends the dialog, and otherwise 1, a word
;; Uses: d1-d2, a0-a2
.proc HandleDialogButton
    .enum Frame
        LOCALS = -$1C
        ANSWERS = -$1C
        OTHER_FLAGS = -$10
        OTHER_STATE = -$E
        BEFORE = -$C
        GOES_ON = -$A
        FLAGS = -8
        STATE = -6
        GROUP = -4
        DOUBLE_CLICK = -2
        TREE = 8
        OBJECT = $C
        CLICKS = $E
        NEXT = $10
    .endenum
    ; D5: the other. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w #1,[Frame::GOES_ON,a6]
    clr.w [Frame::DOUBLE_CLICK,a6]
    move.l a6,[a7]
    subq.l #-Frame::FLAGS,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectState
    addq.l #6,a7
    move.w d0,[Frame::STATE,a6]

    ; Pressing the button on this kind of object ends the dialog, whether it can be selected or not.
    btst #6,[Frame::FLAGS + 1,a6]
    beq TestSelectable
    cmpi.w #2,[Frame::CLICKS,a6]
    bne EndsAtOnce
    move.w #$8000,[Frame::DOUBLE_CLICK,a6]
    EndsAtOnce:
    clr.w [Frame::GOES_ON,a6]
    TestSelectable:
    btst #0,[Frame::FLAGS + 1,a6]
    beq.w TestIfEnds
    btst #3,[Frame::STATE + 1,a6]
    bne.w TestIfEnds
    btst #4,[Frame::FLAGS + 1,a6]
    beq.w FollowMouse
    move.l a6,[a7]
    addi.l #Frame::BEFORE,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #6,a7
    move.w d0,[Frame::GROUP,a6]
    movea.l d7,a0
    move.w [Frame::GROUP,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],d5
    bra TestIfGroupDone
    NextOfGroup:
    move.l a6,[a7]
    addi.l #Frame::OTHER_FLAGS,[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectState
    addq.l #6,a7
    move.w d0,[Frame::OTHER_STATE,a6]
    btst #4,[Frame::OTHER_FLAGS + 1,a6] ; <ObjectFlag::ONE_OF_GROUP>
    beq GoOn
    btst #0,[Frame::OTHER_STATE + 1,a6] ; <ObjectState::SELECTED>
    bne ChangeSelection
    cmp.w d6,d5
    bne GoOn
    ChangeSelection:
    cmp.w d6,d5
    bne Deselect
    ori.w #ObjectState::SELECTED,[Frame::OTHER_STATE,a6]
    move.w [Frame::OTHER_STATE,a6],[Frame::STATE,a6]
    bra DrawIt
    Deselect:
    andi.w #~ObjectState::SELECTED & $FFFF,[Frame::OTHER_STATE,a6]
    DrawIt:
    move.w #1,[a7]
    move.w [Frame::OTHER_STATE,a6],-[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    GoOn:
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d5
    TestIfGroupDone:
    cmp.w [Frame::GROUP,a6],d5
    bne NextOfGroup
    bra WaitForRelease
    FollowMouse:
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::STATE,a6],d0
    moveq #ObjectState::SELECTED,d1
    eor.w d1,d0
    move.w d0,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem WatchObject
    addq.l #8,a7
    tst.w d0
    beq WaitForRelease
    eori.w #ObjectState::SELECTED,[Frame::STATE,a6]

    ; With an object that ends the dialog when it is pressed, it doesn't wait for the button.
    WaitForRelease:
    tst.w [Frame::GOES_ON,a6]
    beq TestIfEnds
    move.w [Frame::FLAGS,a6],d0
    and.w #ObjectFlag::SELECTABLE | ObjectFlag::EDITABLE,d0
    beq TestIfEnds
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    CallGem WaitForButton
    addq.l #6,a7
    TestIfEnds:
    btst #0,[Frame::STATE + 1,a6]
    beq TellObject
    btst #2,[Frame::FLAGS + 1,a6]
    beq TellObject
    clr.w [Frame::GOES_ON,a6]
    TellObject:
    tst.w [Frame::GOES_ON,a6]

    ; The object is told when it can be typed in or has ended the dialog, and else 0.
    beq Return
    btst #3,[Frame::FLAGS + 1,a6]
    bne Return
    clr.w d6
    Return:
    move.w d6,d0
    or.w [Frame::DOUBLE_CLICK,a6],d0
    movea.l [Frame::NEXT,a6],a1
    move.w d0,[a1]
    move.w [Frame::GOES_ON,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.else

;; Handles a click on an object of a dialog: the AES's `form_button`.
;;
;; Only an object that can be selected and isn't disabled changes its state. With <ObjectFlag::ONE_OF_GROUP> it becomes
;; selected, and the others of its group no longer are. Without, the mouse is followed until the button is let go, and
;; the state changes when the mouse is in the object then.
;; In: a7 = the stack, with the return address, the tree, the object, the number of clicks, two words, and the address
;;   for the object: that to type in next or that ended the dialog, in which case bit 15 tells a double click on an
;;   object with <ObjectFlag::ENDS_ON_PRESS>. 0 stands for an object that can't be typed in.
;; Out: d0 = 0 when the click ends the dialog, and otherwise 1, a word
;; Uses: d1-d2, a0-a2
.proc HandleDialogButton
    .enum Frame
        LOCALS = -$1A
        ANSWERS = -$1A
        OTHER_FLAGS = -$E
        OTHER_STATE = -$C
        GOES_ON = -$A
        FLAGS = -8
        STATE = -6
        GROUP = -4
        DOUBLE_CLICK = -2
        TREE = 8
        OBJECT = $C
        CLICKS = $E
        NEXT = $10
    .endenum
    ; D5: the other. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w #1,[Frame::GOES_ON,a6]
    clr.w [Frame::DOUBLE_CLICK,a6]
    move.l a6,[a7]
    subq.l #-Frame::FLAGS,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectState
    addq.l #6,a7
    move.w d0,[Frame::STATE,a6]

    ; Pressing the button on this kind of object ends the dialog, whether it can be selected or not.
    btst #6,[Frame::FLAGS + 1,a6] ; <ObjectFlag::ENDS_ON_PRESS>
    beq TestSelectable
    cmpi.w #2,[Frame::CLICKS,a6]
    bne EndsAtOnce
    move.w #-$8000,[Frame::DOUBLE_CLICK,a6]
    EndsAtOnce:
    clr.w [Frame::GOES_ON,a6]
    TestSelectable:
    btst #0,[Frame::FLAGS + 1,a6] ; <ObjectFlag::SELECTABLE>
    beq.w TestIfEnds
    btst #3,[Frame::STATE + 1,a6] ; <ObjectState::DISABLED>
    bne.w TestIfEnds
    btst #4,[Frame::FLAGS + 1,a6] ; <ObjectFlag::ONE_OF_GROUP>
    beq.w FollowMouse

    ; The group is all objects with this flag that belong to the same object.
    move.w d6,[a7]
    move.l d7,-[a7]
    CallGem FindParent
    addq.l #4,a7
    move.w d0,[Frame::GROUP,a6]
    movea.l d7,a0
    move.w [Frame::GROUP,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],d5
    bra TestIfGroupDone
    NextOfGroup:
    move.l a6,[a7]
    addi.l #Frame::OTHER_FLAGS,[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectState
    addq.l #6,a7
    move.w d0,[Frame::OTHER_STATE,a6]
    btst #4,[Frame::OTHER_FLAGS + 1,a6] ; <ObjectFlag::ONE_OF_GROUP>
    beq GoOn
    btst #0,[Frame::OTHER_STATE + 1,a6] ; <ObjectState::SELECTED>
    bne ChangeSelection
    cmp.w d6,d5
    bne GoOn
    ChangeSelection:
    cmp.w d6,d5
    bne Deselect
    ori.w #ObjectState::SELECTED,[Frame::OTHER_STATE,a6]
    move.w [Frame::OTHER_STATE,a6],[Frame::STATE,a6]
    bra DrawIt
    Deselect:
    andi.w #~ObjectState::SELECTED & $FFFF,[Frame::OTHER_STATE,a6]
    DrawIt:
    move.w #1,[a7]
    move.w [Frame::OTHER_STATE,a6],-[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    GoOn:
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d5
    TestIfGroupDone:
    cmp.w [Frame::GROUP,a6],d5
    bne NextOfGroup
    bra WaitForRelease
    FollowMouse:
    move.w [Frame::STATE,a6],[a7]
    move.w [Frame::STATE,a6],d0
    moveq #ObjectState::SELECTED,d1
    eor.w d1,d0
    move.w d0,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem WatchObject
    addq.l #8,a7
    tst.w d0
    beq WaitForRelease
    eori.w #ObjectState::SELECTED,[Frame::STATE,a6]

    ; With an object that ends the dialog when it is pressed, it doesn't wait for the button.
    WaitForRelease:
    tst.w [Frame::GOES_ON,a6]
    beq TestIfEnds
    move.w [Frame::FLAGS,a6],d0
    and.w #ObjectFlag::SELECTABLE | ObjectFlag::EDITABLE,d0
    beq TestIfEnds
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.w -[a7]
    move.l #1 << 16 | 1,-[a7]
    CallGem WaitForButton
    addq.l #6,a7
    TestIfEnds:
    btst #0,[Frame::STATE + 1,a6] ; <ObjectState::SELECTED>
    beq TellObject
    btst #2,[Frame::FLAGS + 1,a6] ; <ObjectFlag::ENDS_DIALOG>
    beq TellObject
    clr.w [Frame::GOES_ON,a6]
    TellObject:
    tst.w [Frame::GOES_ON,a6]

    ; The object is told when it can be typed in or has ended the dialog, and else 0.
    beq Return
    btst #3,[Frame::FLAGS + 1,a6] ; <ObjectFlag::EDITABLE>
    bne Return
    clr.w d6
    Return:
    move.w d6,d0
    or.w [Frame::DOUBLE_CLICK,a6],d0
    movea.l [Frame::NEXT,a6],a1
    move.w d0,[a1]
    move.w [Frame::GOES_ON,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.endif

;; Has the user fill in a dialog: the AES's `form_do`.
;;
;; The mouse and the keys belong to the process until the dialog ends.
;; In: a7 = the stack, with the return address, the tree, and the field to type in first, or 0 for the tree's first, a
;;   word
;; Out: d0 = the object that ended the dialog, with bit 15 for a double click on one with <ObjectFlag::ENDS_ON_PRESS>, a
;;   word
;; Uses: d1-d2, a0-a2
.proc RunDialog
    .enum Frame
        LOCALS = -$14
        ANSWERS = -$14
        KEY = -$C
        CLICKS = -$A
        LETTER = -8
        GOES_ON = -6
        HAPPENED = -4
        NEXT = -2
        TREE = 8
        FIELD = $C
    .endenum
    ; D7: the tree. D6: the field that is typed in.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w #1,[a7]
    CallGem TakeMouse
    CallGem DropKeys
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    move.w [Frame::FIELD,a6],[a7]
    move.l d7,-[a7]
    CallGem FindField
    addq.l #4,a7
    move.w d0,[Frame::NEXT,a6]
    clr.w d6
    move.w #1,[Frame::GOES_ON,a6]
    bra.w TestIfDone
    NextEvent:
    tst.w [Frame::NEXT,a6]
    beq Await
    cmp.w [Frame::NEXT,a6],d6
    beq Await
    move.w [Frame::NEXT,a6],d6

    ; Another field gets the cursor.
    clr.w [Frame::NEXT,a6]
    move.w #1,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LETTER,[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem EditField
    adda.l #12,a7
    Await:
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.l -[a7]
    move.l #LEFT_CLICKS,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #GemEvent::KEY | GemEvent::BUTTON,-[a7]
    CallGem WaitForEvents
    adda.l #22,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #0,[Frame::HAPPENED + 1,a6] ; <GemEvent::KEY>
    beq TestButton
    move.l a6,[a7]
    subq.l #-Frame::NEXT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEY,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem HandleDialogKey
    adda.l #10,a7
    move.w d0,[Frame::GOES_ON,a6]
    tst.w [Frame::KEY,a6]
    beq TestButton
    move.w #2,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LETTER,[a7]
    move.w [Frame::KEY,a6],-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem EditField
    adda.l #12,a7
    TestButton:
    btst #1,[Frame::HAPPENED + 1,a6] ; <GemEvent::BUTTON>
    beq TestIfFieldChanges
    .if TOS_VERSION < $102
    move.w [Frame::ANSWERS + 2,a6],[a7]
    move.w [Frame::ANSWERS,a6],-[a7]
    .else
    move.l [Frame::ANSWERS,a6],-[a7]
    .endif
    move.w #8,-[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.w d0,[Frame::NEXT,a6]
    cmpi.w #-1,[Frame::NEXT,a6]
    bne HandleClick

    ; A click beside the dialog sounds the bell.
    CallGem SoundBell
    clr.w [Frame::NEXT,a6]
    bra TestIfFieldChanges
    HandleClick:
    move.l a6,[a7]
    subq.l #-Frame::NEXT,[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    move.w [Frame::NEXT,a6],-[a7]
    move.l d7,-[a7]
    CallGem HandleDialogButton
    addq.l #8,a7
    move.w d0,[Frame::GOES_ON,a6]
    TestIfFieldChanges:
    tst.w [Frame::GOES_ON,a6]
    beq HideCursor
    tst.w [Frame::NEXT,a6]
    beq TestIfDone
    cmp.w [Frame::NEXT,a6],d6
    beq TestIfDone
    HideCursor:
    move.w #3,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::LETTER,[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem EditField
    adda.l #12,a7
    TestIfDone:
    tst.w [Frame::GOES_ON,a6]
    bne.w NextEvent
    clr.w [a7]
    CallGem TakeMouse
    move.w [Frame::NEXT,a6],d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Does what is needed before a dialog is drawn and after it is done: the AES's `form_dial`.
;; In: a7 = the stack, with the return address, what to do, a word, and the addresses of the small and the large
;;   rectangle: 1 shows a box that grows from the small to the large one, 2 one that shrinks, and 3 has all in the large
;;   one drawn again. 0, which is to reserve the screen, and all else only lets the AES draw on the whole screen, as the
;;   others do too.
;; Uses: d0-d2, a0-a2
.proc PrepareDialog
    .enum Frame
        REQUEST = 8
        SMALL = $A
        LARGE = $E
    .endenum
    ; D7: the request.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::REQUEST,a6],d7
    movea.l [Frame::SMALL,a6],a5
    movea.l [Frame::LARGE,a6],a4
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    move.w d7,d0
    bra Choose
    Reserve:
    bra Return
    Grow:
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem GrowBox
    addq.l #4,a7
    bra Return
    Shrink:
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem ShrinkBox
    addq.l #4,a7
    bra Return
    DrawAgain:
    move.l a4,[a7]
    CallGem DrawDesktop
    clr.w [a7]
    clr.w -[a7]
    move.l a4,-[a7]
    clr.w -[a7]
    CallGem RedrawWindows
    addq.l #8,a7
    bra Return
    Choose:
    tst.w d0
    beq Reserve
    cmp.w #1,d0
    beq Grow
    cmp.w #2,d0
    beq Shrink
    cmp.w #3,d0
    beq DrawAgain
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Shows an alert whose text is in the AES's own resource.
;; In: a7 = the stack, with the return address, the text's number, a word, the address of what <FormatText> puts into
;;   it, or 0, a long, and the default button, a word
;; Out: d0 = the button that was chosen, from 1 on
;; Uses: d1-d2, a0-a2
.proc ShowSystemAlert
    .enum Frame
        LOCALS = -$E
        TEXT = -$A
        FOUND = -6
        NUMBER = 8
        ARGUMENTS = $A
        DEFAULT = $E
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::NUMBER,a6],[a7]
    CallGem FindSystemText
    move.l d0,[Frame::FOUND,a6]
    move.l d0,[Frame::TEXT,a6]
    tst.l [Frame::ARGUMENTS,a6]
    beq ShowIt
    move.l [Frame::ARGUMENTS,a6],[a7]
    move.l [Frame::FOUND,a6],-[a7]
    move.l #GemData + GemMemory::ALERT_TEXT,-[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l #GemData + GemMemory::ALERT_TEXT,[Frame::TEXT,a6]
    ShowIt:
    move.l [Frame::TEXT,a6],[a7]
    move.w [Frame::DEFAULT,a6],-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Shows the alert for an error of a device, and asks whether to try again. <ShowCriticalError> calls it.
;; In: a7 = the stack, with the return address, the error's place in <ErrorTexts>, and the drive, 0 for A, two words
;; Out: d0 = 0 for the first button, `Cancel` or `OK`, and 1 for the second, `Retry`
;; Uses: d1-d2, a0-a2
.proc ShowErrorAlert
    .enum Frame
        LOCALS = -$12
        LETTER = -$E
        ARGUMENTS = -$C
        ARGUMENT = -8
        BUTTON = -4
        ANSWER = -2
        ERROR = 8
        DRIVE = $A
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DRIVE,a6],d0
    add.w #65,d0
    move.b d0,[Frame::LETTER,a6]
    clr.b [Frame::LETTER + 1,a6]
    lea [Frame::LETTER,a6],a0
    move.l a0,[Frame::ARGUMENT,a6]
    movea.w [Frame::ERROR,a6],a0
    adda.l a0,a0
    movea.l #ErrorButtons,a1
    move.w [0,a0,a1.l],d0
    and.w #$FF,d0
    move.w d0,[Frame::BUTTON,a6]
    movea.w [Frame::ERROR,a6],a0
    adda.l a0,a0
    movea.l #ErrorButtons,a1
    move.w [0,a0,a1.l],d0
    and.w #$FF00,d0
    beq WithoutLetter
    move.l a6,d0
    subq.l #-Frame::ARGUMENT,d0
    bra ShowIt
    WithoutLetter:
    clr.l d0
    ShowIt:
    move.l d0,[Frame::ARGUMENTS,a6]
    move.w [Frame::BUTTON,a6],[a7]
    move.l [Frame::ARGUMENTS,a6],-[a7]
    movea.w [Frame::ERROR,a6],a0
    adda.l a0,a0
    movea.l #ErrorTexts,a1
    move.w [0,a0,a1.l],-[a7]
    CallGem ShowSystemAlert
    addq.l #6,a7
    move.w d0,[Frame::ANSWER,a6]
    cmpi.w #1,[Frame::ANSWER,a6]
    bne TryAgain
    clr.w d0
    bra Return
    TryAgain:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Shows the alert for an error of GEMDOS: the AES's `form_error`.
;; In: a7 = the stack, with the return address and the error's number as PC-DOS has it, a word: 2 for a file that isn't
;;   found. Numbers above 63 do nothing.
;; Out: d0 = 0 for the first button, and also when nothing was shown, and otherwise 1
;; Uses: d1-d2, a0-a2
.proc ShowGemdosError
    .enum Frame
        ERROR = 8
    .endenum
    ; D6: the text's number. D7: the button.
    link a6,#0
    movem.l d5-d7,-[a7]
    cmpi.w #63,[Frame::ERROR,a6]
    ble Choose
    clr.w d0
    bra Return
    Choose:
    move.w [Frame::ERROR,a6],d0
    bra LookUp
    NotFound:
    ; The numbers are those of the resource's texts.
    moveq #19,d6
    bra ShowIt
    NoRoomForDocument:
    moveq #21,d6
    bra ShowIt
    AlreadyThere:
    moveq #22,d6
    bra ShowIt
    NoMemory:
    moveq #25,d6
    bra ShowIt
    NoSuchDrive:
    moveq #23,d6
    bra ShowIt
    .if TOS_VERSION < $102
    DriveNotReady:
    moveq #24,d6
    bra ShowIt
    .endif
    AnyOther:
    moveq #26,d6
    bra ShowIt
    LookUp:
    subq.w #2,d0
    cmp.w #16,d0
    bhi AnyOther
    asl.w #2,d0
    movea.w d0,a0
    adda.l #DosErrorRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Only the text for any other error shows the error's number.
    ShowIt:
    move.w #1,[a7]
    cmp.w #26,d6
    bne WithoutNumber
    move.l a6,-[a7]
    addq.l #Frame::ERROR,[a7]
    bra Show
    WithoutNumber:
    clr.l -[a7]
    Show:
    move.w d6,-[a7]
    CallGem ShowSystemAlert
    addq.l #6,a7
    move.w d0,d7
    cmp.w #1,d7
    bne IsSecond
    clr.w d0
    bra Return
    IsSecond:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc
