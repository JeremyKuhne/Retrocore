; retrocore: style=strict
;; TOS 1.00: RECTANGLES AND TEXTS OF THE AES
;;
;; The smaller tools that the AES and the Desktop of TOS 1.00 share: rectangles, numbers, texts, files' names, and the
;; texts and states of dialogs' objects. Tos.AesHelpers.asm has those of the later versions, and at its start the ones
;; that TOS 1.00 has too.

;; Copies the four words of a rectangle to four places.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and those for the column, the line, the
;;   width and the height
;; Uses: a0-a2
.proc SplitRectangle
    .enum Frame
        AREA = 8
        X = $C
        Y = $10
        WIDTH = $14
        HEIGHT = $18
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l [Frame::X,a6],a0
    move.w [a5],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [Rectangle::Y,a5],[a0]
    movea.l [Frame::WIDTH,a6],a0
    move.w [Rectangle::WIDTH,a5],[a0]
    movea.l [Frame::HEIGHT,a6],a0
    move.w [Rectangle::HEIGHT,a5],[a0]
    ReturnGem SAVED_A5
.endproc

;; Makes a rectangle of four words.
;; In: a7 = the stack, with the return address, the address for the <Rectangle>, and the column, the line, the width and
;;   the height, four words
;; Uses: a0-a2
.proc MakeRectangle
    .enum Frame
        AREA = 8
        X = $C
        Y = $E
        WIDTH = $10
        HEIGHT = $12
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    move.w [Frame::X,a6],[a5]
    move.w [Frame::Y,a6],[Rectangle::Y,a5]
    move.w [Frame::WIDTH,a6],[Rectangle::WIDTH,a5]
    move.w [Frame::HEIGHT,a6],[Rectangle::HEIGHT,a5]
    ReturnGem SAVED_A5
.endproc

;; Moves a rectangle so that it is in another one, and keeps its size. The tests for the right and the bottom come last.
;; In: a7 = the stack, with the return address, the address of the <Rectangle> to be in, and that of the one to move
;; Uses: d0-d1, a0-a1
.proc KeepInRectangle
    .enum Frame
        ROOM = 8
        AREA = $C
    .endenum
    ; A4: the area. A5: the room.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::ROOM,a6],a5
    movea.l [Frame::AREA,a6],a4
    move.w [a4],d0
    cmp.w [a5],d0
    bge TestTop
    move.w [a5],[a4]
    TestTop:
    move.w [Rectangle::Y,a4],d0
    cmp.w [Rectangle::Y,a5],d0
    bge TestRight
    move.w [Rectangle::Y,a5],[Rectangle::Y,a4]
    TestRight:
    move.w [a4],d0
    add.w [Rectangle::WIDTH,a4],d0
    move.w [a5],d1
    add.w [Rectangle::WIDTH,a5],d1
    cmp.w d1,d0
    ble TestBottom
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    sub.w [Rectangle::WIDTH,a4],d0
    move.w d0,[a4]
    TestBottom:
    move.w [Rectangle::Y,a4],d0
    add.w [Rectangle::HEIGHT,a4],d0
    move.w [Rectangle::Y,a5],d1
    add.w [Rectangle::HEIGHT,a5],d1
    cmp.w d1,d0
    ble Return
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    sub.w [Rectangle::HEIGHT,a4],d0
    move.w d0,[Rectangle::Y,a4]
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Copies a rectangle.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and the address for the copy
;; Uses: a0-a1
.proc CopyRectangle
    .enum Frame
        SOURCE = 8
        TARGET = $C
    .endenum
    ; A4: the target. A5: the source.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::SOURCE,a6],a5
    movea.l [Frame::TARGET,a6],a4
    move.w [a5]+,[a4]+
    move.w [a5]+,[a4]+
    move.w [a5]+,[a4]+
    move.w [a5]+,[a4]+
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Makes a rectangle as large as it takes to have another one in it as well.
;; In: a7 = the stack, with the return address, the address of the other <Rectangle>, and that of the one to change
;; Uses: d0-d2, a0-a1
.proc UniteRectangles
    .enum Frame
        OTHER = 8
        AREA = $C
    .endenum
    ; A4: the area. A5: the other. D4: the bottom. D5: the right. D6: the top. D7: the left.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::OTHER,a6],a5
    movea.l [Frame::AREA,a6],a4
    move.w [a4],[a7]
    move.w [Rectangle::WIDTH,a4],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    move.w [Rectangle::WIDTH,a5],d0
    add.w d0,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d5
    move.w [Rectangle::Y,a4],[a7]
    move.w [Rectangle::HEIGHT,a4],d0
    add.w d0,[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [Rectangle::HEIGHT,a5],d0
    add.w d0,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d4
    move.w [a4],[a7]
    move.w [a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d7
    move.w [Rectangle::Y,a4],[a7]
    move.w [Rectangle::Y,a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d6
    move.w d7,[a4]
    move.w d6,[Rectangle::Y,a4]
    move.w d5,d0
    sub.w d7,d0
    move.w d0,[Rectangle::WIDTH,a4]
    move.w d4,d0
    sub.w d6,d0
    move.w d0,[Rectangle::HEIGHT,a4]
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Cuts a rectangle to what it has in common with another one.
;; In: a7 = the stack, with the return address, the address of the other <Rectangle>, and that of the one to change
;; Out: d0 = 1, or 0 when they have nothing in common and the width or the height is 0 or below
;; Uses: d1-d2, a0-a1
.proc IntersectRectangles
    .enum Frame
        OTHER = 8
        AREA = $C
    .endenum
    ; A4: the area. A5: the other. D4: the bottom. D5: the right. D6: the top. D7: the left.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::OTHER,a6],a5
    movea.l [Frame::AREA,a6],a4
    move.w [a5],[a7]
    move.w [Rectangle::WIDTH,a5],d0
    add.w d0,[a7]
    move.w [a4],-[a7]
    move.w [Rectangle::WIDTH,a4],d0
    add.w d0,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d5
    move.w [Rectangle::Y,a5],[a7]
    move.w [Rectangle::HEIGHT,a5],d0
    add.w d0,[a7]
    move.w [Rectangle::Y,a4],-[a7]
    move.w [Rectangle::HEIGHT,a4],d0
    add.w d0,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d4
    move.w [a5],[a7]
    move.w [a4],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d7
    move.w [Rectangle::Y,a5],[a7]
    move.w [Rectangle::Y,a4],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d6
    move.w d7,[a4]
    move.w d6,[Rectangle::Y,a4]
    move.w d5,d0
    sub.w d7,d0
    move.w d0,[Rectangle::WIDTH,a4]
    move.w d4,d0
    sub.w d6,d0
    move.w d0,[Rectangle::HEIGHT,a4]
    cmp.w d7,d5
    ble NothingInCommon
    cmp.w d6,d4
    bgt AnswerYes
    NothingInCommon:
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Tells whether a point is in a rectangle.
;; In: a7 = the stack, with the return address, the column and the line, two words, and the address of the <Rectangle>
;; Out: d0 = 1 when it is, or 0
;; Uses: d1-d2, a0
.proc IsInRectangle
    .enum Frame
        X = 8
        Y = $A
        AREA = $C
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    movea.l [Frame::AREA,a6],a5
    cmp.w [a5],d7
    blt AnswerNo
    cmp.w [Rectangle::Y,a5],d6
    blt AnswerNo
    move.w [a5],d0
    add.w [Rectangle::WIDTH,a5],d0
    cmp.w d0,d7
    bge AnswerNo
    move.w [Rectangle::Y,a5],d0
    add.w [Rectangle::HEIGHT,a5],d0
    cmp.w d0,d6
    bge AnswerNo
    moveq #1,d0
    bra Return
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells whether two rectangles have the same place and size.
;; In: a7 = the stack, with the return address and the addresses of two <Rectangle> records
;; Out: d0 = 1 when they have, or 0
;; Uses: a0-a1
.proc IsSameRectangle
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    ; A4: the second. A5: the first. D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::FIRST,a6],a5
    movea.l [Frame::SECOND,a6],a4
    clr.w d7
    bra TestIndex
    NextWord:
    cmpm.w [a5]+,[a4]+
    beq IsSame
    clr.w d0
    bra Return
    IsSame:
    addq.w #1,d7
    TestIndex:
    cmp.w #4,d7
    blt NextWord
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Copies bytes, from the first one on.
;; In: a7 = the stack, with the return address, how many they are, a word, where they are, and where to put them
;; Uses: d0, a0-a1
.proc CopyCountedBytes
    .enum Frame
        COUNT = 8
        SOURCE = $A
        TARGET = $E
    .endenum
    ; A4: the target. A5: the source. D7: the count.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    movea.l [Frame::SOURCE,a6],a5
    movea.l [Frame::TARGET,a6],a4
    NextByte:
    move.b [a5]+,[a4]+
    subq.w #1,d7
    bne NextByte
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Tells the smaller one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the smaller one, a word
.proc GetSmaller
    .enum Frame
        FIRST = 8
        SECOND = $A
    .endenum
    link a6,#-4
    move.w [Frame::FIRST,a6],d0
    cmp.w [Frame::SECOND,a6],d0
    bge TakeSecond
    move.w [Frame::FIRST,a6],d0
    bra Return
    TakeSecond:
    move.w [Frame::SECOND,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Tells the larger one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the larger one, a word
.proc GetLarger
    .enum Frame
        FIRST = 8
        SECOND = $A
    .endenum
    link a6,#-4
    move.w [Frame::FIRST,a6],d0
    cmp.w [Frame::SECOND,a6],d0
    ble TakeSecond
    move.w [Frame::FIRST,a6],d0
    bra Return
    TakeSecond:
    move.w [Frame::SECOND,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Fills memory with a byte.
;; In: a7 = the stack, with the return address, how many bytes to fill and the byte, two words, and the address
;; Uses: d0-d1, a0
.proc FillMemory
    .enum Frame
        COUNT = 8
        VALUE = $A
        ADDRESS = $C
    .endenum
    ; A5: the address. D6: the value. D7: the count.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    move.b [Frame::VALUE + 1,a6],d6
    movea.l [Frame::ADDRESS,a6],a5
    NextByte:
    move.b d6,[a5]+
    subq.w #1,d7
    bne NextByte
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Makes a capital of a small letter from `a` to `z`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = the character, a word
.proc ToCapital
    .enum Frame
        CHARACTER = 8
    .endenum
    ; D7: the character.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.b [Frame::CHARACTER + 1,a6],d7
    cmp.b #'a',d7
    blt NotSmall
    cmp.b #'z',d7
    bgt NotSmall
    move.b d7,d0
    ext.w d0
    add.w #'A' - 'a' & $FFFF,d0
    bra Return
    bra Return
    NotSmall:
    move.b d7,d0
    ext.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Finds a character in a text.
;; In: a7 = the stack, with the return address, the text's address, and the character, a word
;; Out: d0 = the address of the first one, or of the 0 at the end when there is none
;; Uses: a1
.proc FindCharacter
    .enum Frame
        TEXT = 8
        CHARACTER = $C
    .endenum
    ; A5: the text. D7: the character.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    move.b [Frame::CHARACTER + 1,a6],d7
    bra TestText
    NextCharacter:
    addq.l #1,a5
    TestText:
    tst.b [a5]
    beq Found
    cmp.b [a5],d7
    bne NextCharacter
    Found:
    move.l a5,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Counts the characters of a text.
;; In: a7 = the stack, with the return address and the text's address
;; Out: d0 = the number, a word
;; Uses: a0
.proc MeasureText
    .enum Frame
        TEXT = 8
    .endenum
    ; A5: the text. D7: the count.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    clr.w d7
    bra TestText
    NextCharacter:
    addq.w #1,d7
    TestText:
    tst.b [a5]+
    bne NextCharacter
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Tells whether two texts are the same.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 1 when they are, or 0
;; Uses: a0-a1
.proc IsSameText
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    ; A4: the second. A5: the first.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FIRST,a6],a5
    movea.l [Frame::SECOND,a6],a4
    bra TestEnd
    NextCharacter:
    cmpm.b [a5]+,[a4]+
    beq TestEnd
    clr.w d0
    bra Return
    TestEnd:
    tst.b [a5]
    bne NextCharacter
    tst.b [a4]
    beq AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Tells which one of two texts comes first by its characters' numbers, which are taken with a sign: those from $80 on
;; come before all others.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 0 when they are the same, below 0 when the first one comes first, or above 0, a word
;; Uses: d1, a0-a1
.proc CompareTexts
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestCharacter
    IsSame:
    movea.l [Frame::FIRST,a6],a0
    move.b [0,a0,d7.w],d0
    ext.w d0
    addq.w #1,d7
    tst.b d0
    bne TestCharacter
    clr.w d0
    bra Return
    TestCharacter:
    movea.l [Frame::FIRST,a6],a0
    move.b [0,a0,d7.w],d0
    ext.w d0
    movea.l [Frame::SECOND,a6],a1
    move.b [0,a1,d7.w],d1
    ext.w d1
    cmp.w d1,d0
    beq IsSame
    movea.l [Frame::FIRST,a6],a0
    move.b [0,a0,d7.w],d0
    ext.w d0
    movea.l [Frame::SECOND,a6],a1
    move.b [0,a1,d7.w],d1
    ext.w d1
    sub.w d1,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Copies a text and tells where the copy ends.
;; In: a7 = the stack, with the return address, the text's address, and where to put it
;; Out: d0 = the address behind the copy's 0
;; Uses: a0-a1
.proc CopyTextToEnd
    .enum Frame
        TEXT = 8
        TARGET = $C
    .endenum
    ; A4: the target. A5: the text.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::TARGET,a6],a4
    NextCharacter:
    move.b [a5]+,[a4]+
    bne NextCharacter
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Copies the characters of a text that come before a certain one, or all when it isn't in the text. No 0 is put behind
;; them.
;; In: a7 = the stack, with the return address, the text's address, where to put it, and the character, a word
;; Out: d0 = the address behind the copy
;; Uses: a0-a1
.proc CopyTextUpTo
    .enum Frame
        TEXT = 8
        TARGET = $C
        CHARACTER = $10
    .endenum
    ; A4: the target. A5: the text. D7: the character.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::TARGET,a6],a4
    move.b [Frame::CHARACTER + 1,a6],d7
    bra TestText
    NextCharacter:
    move.b [a5]+,[a4]+
    TestText:
    tst.b [a5]
    beq AtEnd
    cmp.b [a5],d7
    bne NextCharacter
    AtEnd:
    move.l a4,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Adds a text to the end of another one.
;; In: a7 = the stack, with the return address, the address of the text to add, and that of the other one
;; Out: d0 = the address behind the 0 at the end
;; Uses: a0-a1
.proc AppendText
    .enum Frame
        TEXT = 8
        TARGET = $C
    .endenum
    ; A4: the target. A5: the text.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::TARGET,a6],a4
    bra TestTarget
    NextOfTarget:
    addq.l #1,a4
    TestTarget:
    tst.b [a4]
    bne NextOfTarget
    NextCharacter:
    move.b [a5]+,[a4]+
    bne NextCharacter
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Makes the form of a file's name in which eight characters come before the ending, without a point. Spaces fill up the
;; eight when there is an ending or a point.
;; In: a7 = the stack, with the return address, the name's address, and where to put the other form
;; Uses: d0-d2, a0-a2
.proc SplitFileName
    .enum Frame
        NAME = 8
        TARGET = $C
    .endenum
    ; A3: the next. A4: the target. A5: the name. D7: the spaces.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    movea.l [Frame::TARGET,a6],a4
    movea.l a5,a3
    bra TestPoint
    NextCharacter:
    move.b [a3]+,[a4]+
    TestPoint:
    tst.b [a3]
    beq FillUp
    cmpi.b #'.',[a3]
    bne NextCharacter
    FillUp:
    tst.b [a3]
    beq SetEnd
    moveq #8,d0
    move.l a3,d1
    sub.l a5,d1
    sub.l d1,d0
    move.w d0,d7
    bra TestSpaces
    AddSpace:
    move.b #' ',[a4]+
    TestSpaces:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne AddSpace
    addq.l #1,a3
    bra TestEnding
    NextOfEnding:
    move.b [a3]+,[a4]+
    TestEnding:
    tst.b [a3]
    bne NextOfEnding
    SetEnd:
    clr.b [a4]
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Makes a file's name of the form that <SplitFileName> makes: leaves out the spaces of the first eight characters, and
;; puts a point before the ending.
;; In: a7 = the stack, with the return address, the address of the form, and where to put the name
;; Uses: d0-d1, a0-a1
.proc JoinFileName
    .enum Frame
        NAME = 8
        TARGET = $C
    .endenum
    ; A3: the next. A4: the target. A5: the name. D7: the character.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    movea.l [Frame::TARGET,a6],a4
    movea.l a5,a3
    bra TestCharacter
    NextCharacter:
    move.b [a3]+,d7
    cmp.b #' ',d7
    beq TestCharacter
    move.b d7,[a4]+
    TestCharacter:
    tst.b [a3]
    beq TestEnding
    move.l a3,d0
    sub.l a5,d0
    cmp.l #8,d0
    blt NextCharacter
    TestEnding:
    tst.b [a3]
    beq SetEnd
    move.b #'.',[a4]+
    bra TestEnd
    NextOfEnding:
    move.b [a3]+,[a4]+
    TestEnd:
    tst.b [a3]
    bne NextOfEnding
    SetEnd:
    clr.b [a4]
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Puts a text into an object whose details are an <EditedText>, and tells where it is.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the text's address, the address for the
;;   text's place, a long, and the address for its room, <EditedText::TEXT_BYTES>, a word
;; Uses: d0-d2, a0-a1
.proc SetFieldText
    .enum Frame
        TREE = 8
        OBJECT = $C
        TEXT = $E
        PLACE = $12
        ROOM = $16
    .endenum
    ; A5: the place. D7: the details.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::PLACE,a6],a5
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::DETAILS,d0
    movea.l d0,a0
    move.l [a0],d7
    movea.l d7,a0
    move.l [a0],[a5]
    move.l [Frame::TEXT,a6],[a7]
    move.l [a5],-[a7]
    CallGem CopyText
    addq.l #4,a7
    movea.l [Frame::ROOM,a6],a0
    movea.l d7,a1
    adda.l #EditedText::TEXT_BYTES,a1
    move.w [a1],[a0]
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Puts a text into an object whose details are an <EditedText>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the text's address
;; Uses: d0-d2, a0-a1
.proc SetDialogText
    .enum Frame
        LOCALS = -$A
        ROOM = -6
        PLACE = -4
        TREE = 8
        OBJECT = $C
        TEXT = $E
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #-Frame::ROOM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PLACE,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetFieldText
    adda.l #14,a7
    ReturnGem 0
.endproc

;; Copies the text of an object whose details are an <EditedText>, for <GetDialogText>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and where to put the text
;; Out: d0 = the number of its characters, as <CopyText> counts them
;; Uses: d1-d2, a0-a2
.proc ReadDialogText
    .enum Frame
        LOCALS = -8
        TEXT = -4
        TREE = 8
        OBJECT = $C
        TARGET = $E
    .endenum
    link a6,#Frame::LOCALS
    movea.l #ScreenObject::DETAILS,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l [0,a0,d1.l],a0
    move.l [a0],[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Copies the text of an object whose details are an <EditedText>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and where to put the text
;; Out: d0 = the number of its characters
;; Uses: d1-d2, a0-a1
.proc GetDialogText
    .enum Frame
        TREE = 8
        OBJECT = $C
        TARGET = $E
    .endenum
    link a6,#-4
    move.l [Frame::TARGET,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ReadDialogText
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Gives an object one of two states, depending on some bits of a word.
;; In: a7 = the stack, with the return address, the tree, and five words: the object, the word, the bits to test, the
;;   <ObjectState> when one of them is set, and that when none is
;; Uses: d0-d1, a1
.proc SetDialogState
    .enum Frame
        TREE = 8
        OBJECT = $C
        WORD = $E
        BITS = $10
        STATE_SET = $12
        STATE_NOT_SET = $14
    .endenum
    link a6,#-4
    move.w [Frame::WORD,a6],d0
    and.w [Frame::BITS,a6],d0
    beq NoneSet
    move.w [Frame::STATE_SET,a6],d0
    bra SetState
    NoneSet:
    clr.w d0
    move.w [Frame::STATE_NOT_SET,a6],d0
    SetState:
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    add.l #ScreenObject::STATE,d1
    movea.l d1,a1
    move.w d0,[a1]
    ReturnGem 0
.endproc

;; Tells which one of some objects behind each other in the tree is selected.
;; In: a7 = the stack, with the return address, the tree, the first object, and how many they are, two words
;; Out: d0 = the number of the first one that is, 0 for the first object, or -1 when none is
;; Uses: d1, a0
.proc FindSelected
    .enum Frame
        LOCALS = -6
        INDEX = -2
        TREE = 8
        OBJECT = $C
        COUNT = $E
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::INDEX,a6]
    bra TestIndex
    NextObject:
    move.w [Frame::OBJECT,a6],d0
    add.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::STATE + 1,d0
    movea.l d0,a0
    btst #0,[a0]
    beq NotThis
    move.w [Frame::INDEX,a6],d0
    bra Return
    NotThis:
    addq.w #1,[Frame::INDEX,a6]
    TestIndex:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::COUNT,a6],d0
    blt NextObject
    moveq #-1,d0
    Return:
    ReturnGem 0
.endproc

;; Tells which one of two buttons behind each other in the tree has ended a dialog, and makes it normal again.
;; In: a7 = the stack, with the return address, the tree, the first button, and the second one, which nothing uses, two
;;   words
;; Out: d0 = 1 for the first one, 0 for the second one, or -1 when neither is selected
;; Uses: d1-d2, a0-a2
.proc TakeSelection
    .enum Frame
        TREE = 8
        OBJECT = $C
        UNUSED = $E
    .endenum
    ; D4: the index. D6: the object. D7: the tree.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::UNUSED,a6],d5
    move.w #2,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected
    addq.l #6,a7
    move.w d0,d4
    cmp.w #-1,d4
    beq Return
    movea.l d7,a0
    move.w d6,d1
    add.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #$A,a0
    clr.w [a0]
    tst.w d4
    beq AnswerYes
    AnswerNo:
    clr.w d0
    bra Answer
    AnswerYes:
    moveq #1,d0
    Answer:
    move.w d0,d4
    Return:
    move.w d4,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Copies a text and puts numbers and other texts into it: `%L` stands for a long, `%W` for a word without a sign, and
;; `%S` for a text. `%%` stands for the character itself. After a `%`, any other character is left out with it.
;; In: a7 = the stack, with the return address, where to put the text, the text's address, and the address of the
;;   values, each a long but for `%W`, which takes the first half of a long
;; Uses: d0-d2, a0-a2
.proc FormatText
    .enum Frame
        LOCALS = -$14
        DIGIT = -$14
        TEXT = -$12
        DIGITS = -$E
        IS_NUMBER = -2
        TARGET = 8
        FORMAT = $C
        VALUES = $10
    .endenum
    ; A3: the digit. A4: the format. A5: the target. D5: the tenth. D6: the number. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::TARGET,a6],a5
    movea.l [Frame::FORMAT,a6],a4
    clr.w d7
    bra.w TestEnd
    NextCharacter:
    cmpi.b #'%',[a4]
    beq TakeKind
    move.b [a4]+,[a5]+
    bra.w TestEnd
    TakeKind:
    addq.l #1,a4
    clr.w [Frame::IS_NUMBER,a6]
    move.b [a4]+,d0
    ext.w d0
    bra ChooseKind
    PutPercent:
    move.b #'%',[a5]+
    bra.w TestIfNumber
    TakeLong:
    movea.w d7,a0
    adda.l a0,a0
    adda.l [Frame::VALUES,a6],a0
    move.l [a0],d6
    addq.w #2,d7
    move.w #1,[Frame::IS_NUMBER,a6]
    bra TestIfNumber
    TakeWord:
    movea.l [Frame::VALUES,a6],a0
    movea.w d7,a1
    adda.l a1,a1
    clr.w d0
    move.w [0,a0,a1.l],d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,d6
    addq.w #2,d7
    move.w #1,[Frame::IS_NUMBER,a6]
    bra TestIfNumber
    TakeText:
    movea.w d7,a0
    adda.l a0,a0
    adda.l [Frame::VALUES,a6],a0
    move.l [a0],[Frame::TEXT,a6]
    addq.w #2,d7
    bra TestText
    NextOfText:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],[a5]+
    addq.l #1,[Frame::TEXT,a6]
    TestText:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne NextOfText
    bra TestIfNumber
    bra TestIfNumber
    ChooseKind:
    cmp.w #'%',d0
    beq PutPercent
    cmp.w #'L',d0
    beq TakeLong
    cmp.w #'S',d0
    beq TakeText
    cmp.w #'W',d0
    beq TakeWord
    TestIfNumber:
    tst.w [Frame::IS_NUMBER,a6]
    beq TestEnd

    ; The digits come from the last one on.
    lea [Frame::DIGITS,a6],a3
    bra TestNumber
    NextDigit:
    move.l #10,-[a7]
    move.l d6,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,d5
    move.l #$A,-[a7]
    move.l d5,-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    move.l d6,d0
    ext.l d0
    sub.l [a7]+,d0
    move.w d0,[Frame::DIGIT,a6]
    move.w [Frame::DIGIT,a6],d0
    add.w #'0',d0
    move.b d0,[a3]+
    move.l d5,d6
    TestNumber:
    tst.l d6
    bne NextDigit
    move.l a6,d0
    add.l #Frame::DIGITS,d0
    cmpa.l d0,a3
    bne PutDigits
    move.b #'0',[a5]+
    bra TestEnd
    PutDigits:
    bra TestDigits
    PutDigit:
    move.b -[a3],[a5]+
    TestDigits:
    move.l a6,d0
    add.l #Frame::DIGITS,d0
    cmpa.l d0,a3
    bne PutDigit
    TestEnd:
    tst.b [a4]
    bne.w NextCharacter
    clr.b [a5]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Tells whether a file's name fits a pattern. In the pattern `?` stands for any character but the point, or for none
;; before a point or at the end, and `*` for all up to the point or the end.
;; In: a7 = the stack, with the return address, the pattern's address, and the name's
;; Out: d0 = 1 when it does, or 0
;; Uses: a0-a1
.proc FitsPattern
    .enum Frame
        PATTERN = 8
        NAME = $C
    .endenum
    ; A4: the name. A5: the pattern.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PATTERN,a6],a5
    movea.l [Frame::NAME,a6],a4
    bra TestEnd
    NextCharacter:
    cmpi.b #'?',[a5]
    bne TestStar
    addq.l #1,a5
    cmpi.b #'.',[a4]
    beq PassedAnyOne
    addq.l #1,a4
    PassedAnyOne:
    bra TestEnd
    TestStar:
    cmpi.b #'*',[a5]
    bne TestSame
    cmpi.b #'.',[a4]
    beq PassStar
    addq.l #1,a4
    bra PassedStar
    PassStar:
    addq.l #1,a5
    PassedStar:
    bra TestEnd
    TestSame:
    move.b [a4],d0
    ext.w d0
    cmp.b [a5],d0
    bne AnswerNo
    addq.l #1,a5
    addq.l #1,a4
    bra TestEnd
    AnswerNo:
    clr.w d0
    bra Return
    TestEnd:
    tst.b [a4]
    beq AtEnd
    tst.b [a5]
    bne NextCharacter

    ; What is left of the pattern may stand for nothing.
    AtEnd:
    bra TestRest
    SkipRest:
    addq.l #1,a5
    TestRest:
    cmpi.b #'*',[a5]
    beq SkipRest
    cmpi.b #'?',[a5]
    beq SkipRest
    cmpi.b #'.',[a5]
    beq SkipRest
    tst.b [a5]
    bne SomethingIsLeft
    tst.b [a4]
    beq AnswerYes
    SomethingIsLeft:
    clr.w d0
    bra Return
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc
