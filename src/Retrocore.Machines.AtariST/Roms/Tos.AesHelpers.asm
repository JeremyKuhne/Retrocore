; retrocore: style=strict
;; TOS: SMALL ROUTINES OF THE AES AND THE DESKTOP
;;
;; Small routines that the AES and the Desktop share: rectangles, texts, memory, and the objects of a tree. Many of them
;; have their end in another one.

;; Copies a text and counts its characters.
;; In: a7 = the stack, with the return address, where to put it, and the text's address
;; Out: d0 = the number of characters without the 0 at the end, for up to 254; the count only has a byte
;; Uses: a0-a1
.proc CopyText
    .enum Frame
        TO = 4
        TEXT = 8
    .endenum
    movea.l [Frame::TEXT,a7],a0
    movea.l [Frame::TO,a7],a1
    clr.l d0
    NextCharacter:
    addq.b #1,d0
    move.b [a0]+,[a1]+
    bne NextCharacter
    subq.w #1,d0
    rts
.endproc

;; Makes a word of each character of a text, for the VDI. The 0 at the end isn't copied.
;; In: a7 = the stack, with the return address, where to put the words, and the text's address
;; Out: d0 = the number of characters, for up to 255
;; Uses: d1, a0-a1
.proc TextToWords
    .enum Frame
        TO = 4
        TEXT = 8
    .endenum
    movea.l [Frame::TEXT,a7],a0
    movea.l [Frame::TO,a7],a1
    clr.l d0
    clr.l d1
    NextCharacter:
    move.b [a0]+,d1
    beq Return
    move.w d1,[a1]+
    addq.b #1,d0
    bra NextCharacter
    Return:
    rts
.endproc

.if TOS_VERSION < $104
;; Fills words with a value. Nothing calls it.
;; In: a7 = the stack, with the return address, the address, and the number and the value, two words
;; Uses: d0, d1, a0
.proc FillWords
    .enum Frame
        TO = 4
        COUNT = 8
        VALUE = $A
    .endenum
    movea.l [Frame::TO,a7],a0
    move.w [Frame::VALUE,a7],d1
    move.w [Frame::COUNT,a7],d0
    beq Return
    NextWord:
    move.w d1,[a0]+
    subq.w #1,d0
    bne NextWord
    Return:
    rts
.endproc

;; Copies bytes into words, whose high halves become 0. Nothing calls it.
;; In: a7 = the stack, with the return address, the addresses of the words and the bytes, and their number, a word. With
;;   0 it copies 65,536.
;; Uses: d0, d1, a0, a1
.proc WidenBytes
    .enum Frame
        TO = 4
        FROM = 8
        COUNT = $C
    .endenum
    movea.l [Frame::TO,a7],a0
    movea.l [Frame::FROM,a7],a1
    move.w [Frame::COUNT,a7],d0
    clr.w d1
    NextByte:
    move.b [a1]+,d1
    move.w d1,[a0]+
    subq.w #1,d0
    bne NextByte
    rts
.endproc
.endif

;; Copies words, from the first one on.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
.proc CopyWordsDown
    .enum Frame
        TO = 4
        FROM = 8
        COUNT = $C
    .endenum
    movea.l [Frame::TO,a7],a0
    movea.l [Frame::FROM,a7],a1
    move.w [Frame::COUNT,a7],d0
    beq Return
    NextWord:
    move.w [a1]+,[a0]+
    subq.w #1,d0
    bne NextWord
    Return:
    rts
.endproc

.if TOS_VERSION < $104
;; Fills words with a value, like <FillWords>, but a value of 0 fills none: a fault, which tests the value in place of
;; the number. Nothing calls it.
;; In: a7 = the stack, with the return address, the address, the number and the value, two words
;; Uses: d0-d1, a0
.proc FillWordsAgain
    movea.l [4,a7],a0
    move.w [8,a7],d0
    move.w [$A,a7],d1
    beq Return
    NextWord:
    move.w d1,[a0]+
    subq.w #1,d0
    bne NextWord
    Return:
    rts
.endproc

;; Measures a text.
;; In: a7 = the stack, with the return address and the text's address
;; Out: d0 = the characters
;; Uses: a0
.proc CountCharacters
    movea.l [4,a7],a0
    clr.w d0
    NextCharacter:
    addq.w #1,d0
    cmpi.b #0,[a0]+
    bne NextCharacter
    subq.w #1,d0
    rts
.endproc
.endif

;; Copies bytes, from the last one on when they go to a higher address, so that the two places can overlap.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
.proc CopyBytesDown
    .enum Frame
        TO = 4
        FROM = 8
        COUNT = $C
    .endenum
    movem.l [Frame::TO,a7],a0-a1
    clr.l d0
    move.w [Frame::COUNT,a7],d0
    beq Return
    cmpa.l a0,a1
    blt FromEnd
    NextByte:
    move.b [a1]+,[a0]+
    subq.w #1,d0
    bne NextByte
    rts
    FromEnd:
    adda.l d0,a1
    adda.l d0,a0
    subq.w #1,d0
    LastByte:
    move.b -[a1],-[a0]
    subq.w #1,d0
    bpl LastByte
    Return:
    rts
.endproc

.if TOS_VERSION >= $102

;; Copies the four words of a rectangle to four places.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and those for the column, the line, the
;;   width and the height
;; Uses: a0-a2
.proc SplitRectangle
    .enum Frame
        AREA = 4
        X = 8
        Y = $C
        WIDTH = $10
        HEIGHT = $14
    .endenum
    movem.l a3-a4,-[a7]
    movem.l [Frame::AREA + 8,a7],a0-a4
    move.w [a0]+,[a1]
    move.w [a0]+,[a2]
    move.w [a0]+,[a3]
    move.w [a0]+,[a4]
    movem.l [a7]+,a3-a4
    rts
.endproc

;; Makes a rectangle of four words.
;; In: a7 = the stack, with the return address, the address for the <Rectangle>, and the column, the line, the width and
;;   the height, four words
;; Uses: a0-a2
.proc MakeRectangle
    .enum Frame
        ANSWER = 4
        WORDS = 8
    .endenum
    movem.l [Frame::ANSWER,a7],a0-a2
    movem.l a1-a2,[a0]
    rts
.endproc

;; Copies a rectangle.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and the address for the copy
;; Uses: a0-a1
.proc CopyRectangle
    .enum Frame
        FROM = 4
        TO = 8
    .endenum
    movem.l [Frame::FROM,a7],a0-a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    rts
.endproc

;; Tells whether a point is in a rectangle.
;; In: a7 = the stack, with the return address, the column and the line, two words, and the address of the <Rectangle>
;; Out: d0 = 1 when it is, or 0
;; Uses: d1-d2, a0
.proc IsInRectangle
    .enum Frame
        PLACE = 4
        AREA = 8
    .endenum
    movem.w [Frame::PLACE,a7],d0-d1
    movea.l [Frame::AREA,a7],a0
    cmp.w [a0],d0
    blt.w TakeSelection::AnswerNo
    cmp.w [Rectangle::Y,a0],d1
    blt.w TakeSelection::AnswerNo
    move.w [a0],d2
    add.w [Rectangle::WIDTH,a0],d2
    cmp.w d2,d0
    bge.w TakeSelection::AnswerNo
    move.w [Rectangle::Y,a0],d2
    add.w [Rectangle::HEIGHT,a0],d2
    cmp.w d2,d1
    bge.w TakeSelection::AnswerNo
    bra.w TakeSelection::AnswerYes
.endproc

;; Tells whether two rectangles have the same place and size.
;; In: a7 = the stack, with the return address and the addresses of two <Rectangle> records
;; Out: d0 = 1 when they have, or 0
;; Uses: a0-a1
.proc IsSameRectangle
    .enum Frame
        FIRST = 4
        SECOND = 8
    .endenum
    movem.l [Frame::FIRST,a7],a0-a1
    cmpm.l [a0]+,[a1]+
    bne.w TakeSelection::AnswerNo
    cmpm.l [a0]+,[a1]+
    bne.w TakeSelection::AnswerNo
    bra.w TakeSelection::AnswerYes
.endproc

;; Cuts a rectangle to what it has in common with another one.
;; In: a7 = the stack, with the return address, the address of the other <Rectangle>, and that of the one to change
;; Out: d0 = 1, or 0 when they have nothing in common and the width or the height is 0 or below
;; Uses: d1-d2, a0-a1
.proc IntersectRectangles
    .enum Frame
        OTHER = 4
        AREA = 8
    .endenum
    movem.l [Frame::OTHER,a7],a0-a1
    move.w [a1],d0
    cmp.w [a0],d0
    bge TestRight
    move.w [a0],d0
    TestRight:
    move.w [a0],d1
    add.w [Rectangle::WIDTH,a0],d1
    move.w [a1],d2
    add.w [Rectangle::WIDTH,a1],d2
    cmp.w d1,d2
    ble SetAcross
    move.w d1,d2
    SetAcross:
    move.w d0,[a1]
    sub.w d0,d2
    move sr,-[a7]
    move.w d2,[Rectangle::WIDTH,a1]
    move.w [Rectangle::Y,a1],d0
    cmp.w [Rectangle::Y,a0],d0
    bge TestBottom
    move.w [Rectangle::Y,a0],d0
    TestBottom:
    move.w [Rectangle::Y,a0],d1
    add.w [Rectangle::HEIGHT,a0],d1
    move.w [Rectangle::Y,a1],d2
    add.w [Rectangle::HEIGHT,a1],d2
    cmp.w d1,d2
    ble SetDown
    move.w d1,d2
    SetDown:
    move.w d0,[Rectangle::Y,a1]
    sub.w d0,d2
    move sr,d0
    move.w d2,[Rectangle::HEIGHT,a1]
    move [a7]+,ccr
    ble.w TakeSelection::AnswerNo
    move d0,ccr
    ble.w TakeSelection::AnswerNo
    bra.w TakeSelection::AnswerYes
.endproc

;; Makes a rectangle as large as it takes to have another one in it as well.
;; In: a7 = the stack, with the return address, the address of the other <Rectangle>, and that of the one to change
;; Uses: d0-d2, a0-a1
.proc UniteRectangles
    .enum Frame
        OTHER = 4
        AREA = 8
    .endenum
    movem.l [Frame::OTHER,a7],a0-a1
    move.w [a1],d0
    cmp.w [a0],d0
    blt TestRight
    move.w [a0],d0
    TestRight:
    move.w [a0],d1
    add.w [Rectangle::WIDTH,a0],d1
    move.w [a1],d2
    add.w [Rectangle::WIDTH,a1],d2
    cmp.w d1,d2
    bgt SetAcross
    move.w d1,d2
    SetAcross:
    sub.w d0,d2
    move.w d0,[a1]
    move.w d2,[Rectangle::WIDTH,a1]
    move.w [Rectangle::Y,a1],d0
    cmp.w [Rectangle::Y,a0],d0
    blt TestBottom
    move.w [Rectangle::Y,a0],d0
    TestBottom:
    move.w [Rectangle::Y,a0],d1
    add.w [Rectangle::HEIGHT,a0],d1
    move.w [Rectangle::Y,a1],d2
    add.w [Rectangle::HEIGHT,a1],d2
    cmp.w d1,d2
    bgt SetDown
    move.w d1,d2
    SetDown:
    sub.w d0,d2
    move.w d0,[Rectangle::Y,a1]
    move.w d2,[Rectangle::HEIGHT,a1]
    rts
.endproc

;; Moves a rectangle so that it is in another one, and keeps its size. The tests for the right and the bottom come last.
;; In: a7 = the stack, with the return address, the address of the <Rectangle> to be in, and that of the one to move
;; Uses: d0-d1, a0-a1
.proc KeepInRectangle
    .enum Frame
        OTHER = 4
        AREA = 8
    .endenum
    movem.l [Frame::OTHER,a7],a0-a1
    move.w [a0],d0
    cmp.w [a1],d0
    blt TestRight
    move.w d0,[a1]
    TestRight:
    add.w [Rectangle::WIDTH,a0],d0
    move.w [a1],d1
    add.w [Rectangle::WIDTH,a1],d1
    cmp.w d1,d0
    bge TestTop
    sub.w [Rectangle::WIDTH,a1],d0
    move.w d0,[a1]
    TestTop:
    move.w [Rectangle::Y,a0],d0
    cmp.w [Rectangle::Y,a1],d0
    blt TestBottom
    move.w d0,[Rectangle::Y,a1]
    TestBottom:
    add.w [Rectangle::HEIGHT,a0],d0
    move.w [Rectangle::Y,a1],d1
    add.w [Rectangle::HEIGHT,a1],d1
    cmp.w d1,d0
    bge Return
    sub.w [Rectangle::HEIGHT,a1],d0
    move.w d0,[Rectangle::Y,a1]
    Return:
    rts
.endproc

;; Copies bytes, from the first one on.
;; In: a7 = the stack, with the return address, how many they are, a word, where they are, and where to put them
;; Uses: d0, a0-a1
.proc CopyCountedBytes
    .enum Frame
        COUNT = 4
        FROM = 6
        TO = $A
    .endenum
    move.w [Frame::COUNT,a7],d0
    movem.l [Frame::FROM,a7],a0-a1
    bra TestIfDone
    NextByte:
    move.b [a0]+,[a1]+
    TestIfDone:
    dbf d0,NextByte
    rts
.endproc

;; Tells the smaller one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the smaller one, a word
.proc GetSmaller
    .enum Frame
        FIRST = 4
        SECOND = 6
    .endenum
    move.w [Frame::FIRST,a7],d0
    cmp.w [Frame::SECOND,a7],d0
    blt GetLarger::Return
    bra GetLarger::Answer
.endproc

;; Tells the larger one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the larger one, a word
.proc GetLarger
    .enum Frame
        FIRST = 4
        SECOND = 6
    .endenum
    move.w [Frame::FIRST,a7],d0
    cmp.w [Frame::SECOND,a7],d0
    bgt Return
    Answer:
    move.w [Frame::SECOND,a7],d0
    Return:
    rts
.endproc

;; Fills memory with a byte.
;; In: a7 = the stack, with the return address, how many bytes to fill and the byte, two words, and the address
;; Uses: d0-d1, a0
.proc FillMemory
    .enum Frame
        COUNT = 4
        BYTE = 6
        TO = 8
    .endenum
    move.w [Frame::COUNT,a7],d0
    move.b [7,a7],d1
    movea.l [Frame::TO,a7],a0
    bra TestIfDone
    NextByte:
    move.b d1,[a0]+
    TestIfDone:
    dbf d0,NextByte
    rts
.endproc

;; Makes a capital of a small letter from `a` to `z`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = the character, a word
.proc ToCapital
    .enum Frame
        CHARACTER = 4
    .endenum
    move.b [5,a7],d0
    ext.w d0
    cmp.w #'a',d0
    blt Return
    cmp.w #'z',d0
    bgt Return
    add.w #-$20,d0
    Return:
    rts
.endproc

;; Counts the characters of a text.
;; In: a7 = the stack, with the return address and the text's address
;; Out: d0 = the number, a word
;; Uses: a0
.proc MeasureText
    .enum Frame
        TEXT = 4
    .endenum
    movea.l [Frame::TEXT,a7],a0
    clr.w d0
    NextCharacter:
    tst.b [a0]+
    beq.w TakeSelection::Answer
    addq.w #1,d0
    bra NextCharacter
.endproc

;; Tells whether two texts are the same.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 1 when they are, or 0
;; Uses: a0-a1
.proc IsSameText
    .enum Frame
        FIRST = 4
        SECOND = 8
    .endenum
    movem.l [Frame::FIRST,a7],a0-a1
    NextCharacter:
    tst.b [a0]
    beq AtEnd
    cmpm.b [a0]+,[a1]+
    beq NextCharacter
    bra.w TakeSelection::AnswerNo
    AtEnd:
    tst.b [a1]
    bne.w TakeSelection::AnswerNo
    bra.w TakeSelection::AnswerYes
.endproc

;; Copies a text and tells where the copy ends.
;; In: a7 = the stack, with the return address, the text's address, and where to put it
;; Out: d0 = the address behind the copy's 0
;; Uses: a0-a1
.proc CopyTextToEnd
    .enum Frame
        TEXT = 4
        TO = 8
    .endenum
    movem.l [Frame::TEXT,a7],a0-a1
    NextCharacter:
    move.b [a0]+,[a1]+
    bne NextCharacter
    bra AppendText::Return
.endproc

;; Copies the characters of a text that come before a certain one, or all when it isn't in the text. No 0 is put behind
;; them.
;; In: a7 = the stack, with the return address, the text's address, where to put it, and the character, a word
;; Out: d0 = the address behind the copy
;; Uses: a0-a1
.proc CopyTextUpTo
    .enum Frame
        TEXT = 4
        TO = 8
        CHARACTER = $C
    .endenum
    movem.l [Frame::TEXT,a7],a0-a1
    move.b [$D,a7],d0
    NextCharacter:
    cmp.b [a0],d0
    beq AppendText::Return
    tst.b [a0]
    beq AppendText::Return
    move.b [a0]+,[a1]+
    bra NextCharacter
.endproc

;; Adds a text to the end of another one.
;; In: a7 = the stack, with the return address, the address of the text to add, and that of the other one
;; Out: d0 = the address behind the 0 at the end
;; Uses: a0-a1
.proc AppendText
    .enum Frame
        TEXT = 4
        TO = 8
    .endenum
    movem.l [Frame::TEXT,a7],a0-a1
    FindEnd:
    tst.b [a1]+
    bne FindEnd
    subq.l #1,a1
    NextCharacter:
    move.b [a0]+,[a1]+
    bne NextCharacter
    Return:
    move.l a1,d0
    rts
.endproc

;; Finds a character in a text.
;; In: a7 = the stack, with the return address, the text's address, and the character, a word
;; Out: d0 = the address of the first one, or of the 0 at the end when there is none
;; Uses: a1
.proc FindCharacter
    .enum Frame
        TEXT = 4
        CHARACTER = 8
    .endenum
    movea.l [Frame::TEXT,a7],a1
    move.b [9,a7],d0
    NextCharacter:
    tst.b [a1]
    beq AppendText::Return
    cmp.b [a1],d0
    beq AppendText::Return
    addq.l #1,a1
    bra NextCharacter
.endproc

;; Tells which one of two texts comes first by its characters' numbers, which are taken with a sign: those from $80 on
;; come before all others.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 0 when they are the same, below 0 when the first one comes first, or above 0, a word
;; Uses: d1, a0-a1
.proc CompareTexts
    .enum Frame
        FIRST = 4
        SECOND = 8
    .endenum
    movem.l [Frame::FIRST,a7],a0-a1
    clr.w d0
    NextCharacter:
    move.b [a0],d1
    cmp.b [a1]+,d1
    bne Differ
    tst.b [a0]+
    beq Return
    bra NextCharacter
    Differ:
    move.b [a0],d0
    ext.w d0
    move.b [-1,a1],d1
    ext.w d1
    sub.w d1,d0
    Return:
    rts
.endproc

;; Makes the form of a file's name in which eight characters come before the ending, without a point. Spaces fill up the
;; eight when there is an ending or a point.
;; In: a7 = the stack, with the return address, the name's address, and where to put the other form
;; Uses: d0, a0-a1
.proc SplitFileName
    .enum Frame
        NAME = 4
        TO = 8
    .endenum
    movem.l [Frame::NAME,a7],a0-a1
    move.w #7,d0
    NextCharacter:
    tst.b [a0]
    beq AtPoint
    cmpi.b #'.',[a0]
    beq AtPoint
    move.b [a0]+,[a1]+
    dbf d0,NextCharacter
    bra PassPoint
    AtPoint:
    tst.b [a0]
    beq JoinFileName::SetEnd
    AddSpace:
    move.b #' ',[a1]+
    dbf d0,AddSpace
    PassPoint:
    tst.b [a0]+
    beq JoinFileName::SetEnd
    CopyEnding:
    tst.b [a0]
    beq JoinFileName::SetEnd
    move.b [a0]+,[a1]+
    bra CopyEnding
.endproc

;; Makes a file's name of the form that <SplitFileName> makes: leaves out the spaces, and puts a point before the
;; ending. In TOS 1.02 a name of eight characters without an ending gets the point too.
;; In: a7 = the stack, with the return address, the address of the form, and where to put the name
;; Uses: d0-d1, a0-a1
.proc JoinFileName
    .enum Frame
        TEXT = 4
        TO = 8
    .endenum
    movem.l [Frame::TEXT,a7],a0-a1
    move.w #7,d0
    NextCharacter:
    move.b [a0]+,d1
    tst.b d1
    beq SetEnd
    cmp.b #' ',d1
    beq TestIfEight
    move.b d1,[a1]+
    TestIfEight:
    dbf d0,NextCharacter
    .if TOS_VERSION >= $104
    tst.b [a0]
    beq SetEnd
    .endif
    move.b #'.',[a1]+
    CopyEnding:
    tst.b [a0]
    beq SetEnd
    move.b [a0]+,[a1]+
    bra CopyEnding
    SetEnd:
    clr.b [a1]
    rts
.endproc

;; Puts a text into an object whose details are an <EditedText>, and tells where it is.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the text's address, the address for the
;;   text's place, a long, and the address for its room, <EditedText::TEXT_BYTES>, a word
;; Uses: d0-d2, a0-a1
.proc SetFieldText
    .enum Frame
        TREE = 4
        OBJECT = 8
        TEXT = $A
        PLACE_ANSWER = $E
        ROOM_ANSWER = $12
    .endenum
    movea.l [Frame::PLACE_ANSWER,a7],a1
    LoadOffset ScreenObject::DETAILS, a0
    bsr.w FindDialogObject
    movea.l [a0],a0
    move.l [a0],[a1]
    move.l a0,-[a7]
    move.l [Frame::TEXT + 4,a7],-[a7]
    move.l [a0],-[a7]
    CallGem CopyText
    addq.l #8,a7
    movea.l [a7]+,a0
    movea.l [Frame::ROOM_ANSWER,a7],a1
    AddOffset EditedText::TEXT_BYTES, a0
    move.w [a0],[a1]
    rts
.endproc

;; Puts a text into an object whose details are an <EditedText>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the text's address
;; Uses: d0-d2, a0-a1
.proc SetDialogText
    .enum Frame
        LOCALS = -8
        ROOM = -6
        PLACE = -4
        TREE = 8
        OBJECT = $C
        TEXT = $E
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::ROOM,a6]
    pea [Frame::PLACE,a6]
    move.l [Frame::TEXT,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNearest SetFieldText
    DropArguments $12
    unlk a6
    rts

.endproc

;; Copies the text of an object whose details are an <EditedText>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and where to put the text
;; Out: d0 = the number of its characters
;; Uses: d1-d2, a0-a1
.proc GetDialogText
    .enum Frame
        TREE = 4
        OBJECT = 8
        TO = $A
    .endenum
    LoadOffset ScreenObject::DETAILS, a0
    bsr.w FindDialogObject
    movea.l [a0],a0
    move.l [a0],-[a7]
    move.l [Frame::TO + 4,a7],-[a7]
    CallGem CopyText
    addq.l #8,a7
    rts

.endproc

;; Gives an object one of two states, depending on some bits of a word.
;; In: a7 = the stack, with the return address, the tree, and five words: the object, the word, the bits to test, the
;;   <ObjectState> when one of them is set, and that when none is
;; Uses: d0, a0
.proc SetDialogState
    .enum Frame
        TREE = 4
        OBJECT = 8
        FLAGS = $A
        TESTED = $C
        IF_SET = $E
        IF_CLEAR = $10
    .endenum
    LoadOffset ScreenObject::STATE, a0
    bsr.w FindDialogObject
    clr.w d0
    move.w [Frame::FLAGS,a7],d0
    and.w [Frame::TESTED,a7],d0
    beq NotSet
    move.w [Frame::IF_SET,a7],[a0]
    bra Return
    NotSet:
    move.w [Frame::IF_CLEAR,a7],[a0]
    Return:
    rts

.endproc

;; Tells which one of some objects behind each other in the tree is selected.
;; In: a7 = the stack, with the return address, the tree, the first object, and how many they are, two words
;; Out: d0 = the number of the first one that is, 0 for the first object, or -1 when none is
;; Uses: d1, a0
.proc FindSelected
    .enum Frame
        TREE = 4
        OBJECT = 8
        COUNT = $A
    .endenum
    LoadOffset ScreenObject::STATE + 1, a0
    bsr.w FindDialogObject
    move.w [Frame::COUNT,a7],d0
    subq.w #1,d0
    move.w d0,d1
    NextObject:
    btst #0,[a0]
    beq NotThis
    sub.w d1,d0
    bra Return
    NotThis:
    AddOffset ScreenObject::SIZE, a0
    dbf d1,NextObject
    move.w d1,d0
    Return:
    rts
.endproc

;; Tells which one of two buttons behind each other in the tree has ended a dialog, and makes it normal again.
;; In: a7 = the stack, with the return address, the tree, and the first button, a word
;; Out: d0 = 1 for the first one, 0 for the second one, or -1 when neither is selected
;; Uses: d1-d2, a0
.proc TakeSelection
    .enum Frame
        TREE = 4
        OBJECT = 8
    .endenum
    move.w #2,-[a7]
    move.w [Frame::OBJECT + 2,a7],-[a7]
    move.l [Frame::TREE + 4,a7],-[a7]
    CallNearest FindSelected
    addq.l #8,a7
    cmp.w #-1,d0
    beq Answer
    move.w d0,d1
    add.w d0,[Frame::OBJECT,a7]
    LoadOffset ScreenObject::STATE, a0
    bsr.w FindDialogObject

    ; The other routines above end here as well: at the next three labels with 0, with 1, or with what D0 has.
    clr.w [a0]
    tst.w d1
    beq AnswerYes
    AnswerNo:
    clr.w d0
    bra Answer
    AnswerYes:
    move.w #1,d0
    Answer:
    rts
.endproc

;; Copies a text and puts numbers and other texts into it: `%L` stands for a long, `%W` for a word without a sign, and
;; `%S` for a text. A long from $80000000 on is taken as below 0, and its digits come out wrong. `%%` stands for the
;; character itself. After a `%`, any other character is left out with it.
;; In: a7 = the stack, with the return address, where to put the text, the text's address, and the address of the
;;   values, each a long, of which a word is the first half
;; Uses: d0-d2, a0-a2
.proc FormatText
    .enum Frame
        TO = $20
        TEXT = $24
        VALUES = $28
    .endenum
    ; A3: where the next character goes. A4: the text. A5: the values, and D3: the place of the next one of them. D4: a
    ; number, and D5: how many digits it has got, which are on the stack.
    movem.l d3-d6/a3-a5,-[a7]
    movem.l [Frame::TO,a7],a3-a5
    clr.w d3
    NextCharacter:
    tst.b [a4]
    beq.w AtEnd
    cmpi.b #'%',[a4]
    beq TakeValue
    move.b [a4]+,[a3]+
    bra NextCharacter
    TakeValue:
    tst.b [a4]+
    move.b [a4]+,d0
    cmp.b #'%',d0
    bne TestLong
    move.b d0,[a3]+
    bra NextCharacter
    TestLong:
    cmp.b #'L',d0
    bne TestWord
    movea.w d3,a0
    adda.l a5,a0
    move.l [a0],d4
    addq.w #4,d3
    bra WriteNumber
    TestWord:
    cmp.b #'W',d0
    bne TestText
    clr.l d4
    movea.w d3,a0
    adda.l a5,a0
    move.w [a0],d4
    addq.w #4,d3
    bra WriteNumber
    TestText:
    cmp.b #'S',d0
    bne NextCharacter
    movea.w d3,a0
    adda.l a5,a0
    movea.l [a0],a0
    addq.w #4,d3
    CopyValue:
    tst.b [a0]
    beq NextCharacter
    move.b [a0]+,[a3]+
    bra CopyValue
    WriteNumber:
    clr.l d5
    .if TOS_VERSION >= $200
    suba.w #$10,a7
    .else
    suba.l #$10,a7
    .endif
    NextDigit:
    tst.l d4
    beq PutDigits
    move.l #$A,-[a7]
    move.l d4,-[a7]
    jsr [DivideNumbers]
    move.l d0,d6
    move.l d0,[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d4,d2
    sub.l d0,d2
    add.w #'0',d2
    move.b d2,[0,a7,d5.w]
    addq.w #1,d5
    move.l d6,d4
    bra NextDigit
    PutDigits:
    subq.w #1,d5
    bge PutDigit
    move.b #'0',[a3]+
    bra NumberDone
    PutDigit:
    move.b [0,a7,d5.w],[a3]+
    dbf d5,PutDigit
    NumberDone:
    DropArguments $10
    bra.w NextCharacter
    AtEnd:
    clr.b [a3]
    movem.l [a7]+,d3-d6/a3-a5
    rts
.endproc

;; Tells whether a file's name fits a pattern. In the pattern `?` stands for any character but the point, or for none
;; before a point or at the end, and `*` for all up to the point or the end.
;; In: a7 = the stack, with the return address, the pattern's address, and the name's
;; Out: d0 = 1 when it does, or 0
;; Uses: a0-a1
.proc FitsPattern
    .enum Frame
        PATTERN = 4
        NAME = 8
    .endenum
    movem.l [Frame::PATTERN,a7],a0-a1
    NextCharacter:
    tst.b [a0]
    beq TestRest
    tst.b [a1]
    beq TestRest
    cmpi.b #'?',[a0]
    bne TestStar
    addq.l #1,a0
    cmpi.b #'.',[a1]
    beq NextCharacter
    PassCharacter:
    addq.l #1,a1
    bra NextCharacter
    TestStar:
    cmpi.b #'*',[a0]
    bne TestCharacter
    cmpi.b #'.',[a1]
    bne PassCharacter
    addq.l #1,a0
    bra NextCharacter
    TestCharacter:
    move.b [a0],d0
    cmp.b [a1],d0
    bne FitsNot
    addq.l #1,a0
    bra PassCharacter
    PassPattern:
    addq.l #1,a0
    TestRest:
    cmpi.b #'*',[a0]
    beq PassPattern

    ; One of the two is at its end. What is left of the pattern may only be points and characters that can stand for
    ; none.
    cmpi.b #'?',[a0]
    beq PassPattern
    cmpi.b #'.',[a0]
    beq PassPattern
    tst.b [a0]
    bne FitsNot
    tst.b [a1]
    bne FitsNot
    move.w #1,d0
    bra Return
    FitsNot:
    clr.w d0
    Return:
    rts
.endproc

;; Tells the address of a field of an object, for the routines above. It takes the tree and the object from the stack of
;; its caller.
;; In: a0 = the field's place in <ScreenObject>; a7 = the stack, with the return address, the caller's one, the tree,
;;   and the object, a word
;; Out: a0 = the address
;; Uses: d0
.proc FindDialogObject
    .enum Frame
        TREE = 8
        OBJECT = $C
    .endenum
    move.w [Frame::OBJECT,a7],d0
    muls #ScreenObject::SIZE,d0
    adda.l [Frame::TREE,a7],a0
    adda.l d0,a0
    rts

.endproc

.endif
