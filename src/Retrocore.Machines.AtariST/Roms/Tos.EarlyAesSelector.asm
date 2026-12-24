; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE FILE SELECTOR
;;
;; The dialog in which the user picks a file's name. Tos.AesSelector.asm has the later versions'. Tos.asm describes the
;; system as a whole.

;; Prepares the file selector: finds its dialog's tree and the place for it in the middle of the screen, <SelectorTree>
;; and <SelectorArea>.
;; Uses: d0-d2, a0-a2
.proc StartSelector
    .enum Frame
        TREE = -4
    .endenum
    link a6,#-8
    move.l a6,[a7]
    subq.l #-Frame::TREE,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.l [Frame::TREE,a6],[SelectorTree]
    move.l #SelectorArea,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Finds where the last name of a path begins. When it is behind a colon without a `\`, it puts one in.
;; In: a7 = the stack, with the return address, the path, and the address to start from, which is the path's end or in
;;   front of a name that doesn't count
;; Out: d0 = the address of the `\`, or the text's start when it has neither that nor a colon
;; Uses: d1-d2, a0-a2
.proc FindPathEnd
    .enum Frame
        PATH = 8
        END = $C
    .endenum
    ; A4: the end. A5: the path.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::END,a6],a4
    bra TestCharacter
    StepBack:
    subq.l #1,a4
    TestCharacter:
    cmpi.b #':',[a4]
    beq Found
    cmpi.b #BACKSLASH,[a4]
    beq Found
    cmpa.l a5,a4
    bne StepBack
    Found:
    cmpi.b #':',[a4]
    bne Return

    ; The text moves on by one character to make room.
    addq.l #1,a4
    move.w #64,[a7]
    move.w #BACKSLASH,-[a7]
    clr.w -[a7]
    move.l a4,-[a7]
    CallGem InsertCharacter
    addq.l #8,a7
    Return:
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Finds the pattern at the end of a path. A path without a folder is replaced by <DefaultPath>.
;; In: a7 = the stack, with the return address, the path, and the address of its end
;; Out: d0 = the pattern's address, behind the last `\`
;; Uses: d1-d2, a0-a2
.proc FindPattern
    .enum Frame
        PATH = 8
        END = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::END,a6],a4
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem FindPathEnd
    addq.l #4,a7
    movea.l d0,a4
    cmpi.b #BACKSLASH,[a4]
    bne TakeDefault
    addq.l #1,a4
    bra Return
    TakeDefault:
    move.l a5,[a7]
    move.l #DefaultPath,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    lea [3,a5],a4
    Return:
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Reads a folder's names into <SelectorNames>: its folders, and the files that fit the pattern. The hidden ones and
;; those of the system are left out. A name goes into the list behind a character for its kind: 7, the picture of a
;; folder, or a space. After 100 names it sounds the bell and stops. The list is then sorted.
;;
;; GEMDOS gets the path as it is. <RunFileSelector> has put `*.*` at its end, so that all folders are shown; the pattern
;; only chooses the files.
;; In: a7 = the stack, with the return address, the path with its pattern, the pattern, and the address for the number
;;   of names, a word
;; Out: d0 = 1, even when there is no such folder
;; Uses: d1-d2, a0-a2
.proc ReadSelectorFolder
    .enum Frame
        LOCALS = -$E
        KEPT = -$E
        PLACE = -$A
        LENGTH = -6
        NAMES = -4
        MORE = -2
        PATH = 8
        PATTERN = $C
        COUNT = $10
    .endenum
    ; D5: the distance of the sort. D6: the first place of the pair that is compared. D7: the place that is sorted in.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.l [BusyShape],[a7]
    CallGem SetMouseShape
    clr.w [Frame::NAMES,a6]
    clr.w [Frame::PLACE,a6]
    clr.w [Frame::LENGTH,a6]
    move.l [SelectorMatch],[a7]
    CallGem CallFsetdta
    move.w #FOLDER_ATTRIBUTE,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,[Frame::MORE,a6]
    bra.w TestMore
    NextName:
    movea.l [SelectorMatch],a0

    ; A name that starts with a point is the folder itself or the one above.
    cmpi.b #'.',[FileMatch::NAME,a0]
    beq.w FindMore
    movea.l [SelectorMatch],a0
    btst #4,[FileMatch::ATTRIBUTES,a0]
    beq IsFile
    moveq #FOLDER_CHARACTER,d0
    bra SetKind
    IsFile:
    moveq #' ',d0
    SetKind:
    movea.l [SelectorMatch],a1
    move.b d0,[FileMatch::BYTES + 3,a1]
    movea.l [SelectorMatch],a0
    cmpi.b #FOLDER_CHARACTER,[FileMatch::BYTES + 3,a0]
    beq TakeName
    move.l [SelectorMatch],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq FindMore
    TakeName:
    move.l [SelectorMatch],[a7]
    addi.l #FileMatch::NAME - 1,[a7]
    move.w [Frame::PLACE,a6],d0
    ext.l d0
    add.l [SelectorNames],d0
    move.l d0,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.w d0,[Frame::LENGTH,a6]
    move.w [Frame::PLACE,a6],d0
    ext.l d0
    movea.w [Frame::NAMES,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l [SelectorPlaces],a1
    move.l d0,[a1]
    move.w [Frame::LENGTH,a6],d0
    addq.w #2,d0
    add.w d0,[Frame::PLACE,a6]
    addq.w #1,[Frame::NAMES,a6]
    FindMore:
    CallGem CallFsnext
    move.w d0,[Frame::MORE,a6]
    cmpi.w #100,[Frame::NAMES,a6]
    blt TestMore
    clr.w [Frame::MORE,a6]
    move.w #BELL,[a7]
    CallGem CallCconout
    TestMore:
    tst.w [Frame::MORE,a6]
    bne.w NextName
    movea.l [Frame::COUNT,a6],a0
    move.w [Frame::NAMES,a6],[a0]
    move.w [Frame::NAMES,a6],d5
    ext.l d5
    divs #2,d5
    bra.w TestIfSorted
    NextDistance:
    ; A shell sort: names that are D5 places apart are put into order, and then D5 is halved.
    move.w d5,d7
    bra.w TestIfPassDone
    NextPair:
    move.w d7,d6
    sub.w d5,d6
    bra.w TestIfAtStart
    ComparePair:
    movea.l [SelectorPlaces],a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a1
    move.l [0,a0,a1.l],d0
    add.l [SelectorNames],d0
    move.l d0,[a7]
    move.l #SelectorLine,-[a7]
    CallGem CopyText
    addq.l #4,a7
    movea.l [SelectorPlaces],a0
    movea.w d6,a1
    adda.w d5,a1
    adda.l a1,a1
    adda.l a1,a1
    move.l [0,a0,a1.l],d0
    add.l [SelectorNames],d0
    move.l d0,[a7]
    move.l #SelectorText,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorText,[a7]
    move.l #SelectorLine,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    tst.w d0
    ble PairDone
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l [SelectorPlaces],a0
    move.l [a0],[Frame::KEPT,a6]
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l [SelectorPlaces],a0
    movea.w d6,a1
    adda.w d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l [SelectorPlaces],a1
    move.l [a1],[a0]
    movea.w d6,a0
    adda.w d5,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l [SelectorPlaces],a0
    move.l [Frame::KEPT,a6],[a0]
    sub.w d5,d6
    TestIfAtStart:
    tst.w d6
    bge.w ComparePair
    PairDone:
    addq.w #1,d7
    TestIfPassDone:
    cmp.w [Frame::NAMES,a6],d7
    blt.w NextPair
    ext.l d5
    divs #2,d5
    TestIfSorted:
    tst.w d5
    bgt.w NextDistance
    move.l [ArrowShape],[a7]
    CallGem SetMouseShape
    moveq #1,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Moves the number of the list's first line by one.
;; In: a7 = the stack, with the return address and three words: the number, how many names there are, and the arrow's
;;   object, <FileSelector::UP> or <FileSelector::DOWN>
;; Out: d0 = the new number, which leaves no empty lines, or the same when there are at most nine names
;; Uses: d1-d2, a0-a2
.proc StepFirstLine
    .enum Frame
        FIRST = 8
        COUNT = $A
        ARROW = $C
    .endenum
    link a6,#0
    movem.l d3-d7,-[a7]
    move.w [Frame::FIRST,a6],d7
    move.w [Frame::COUNT,a6],d6
    move.w [Frame::ARROW,a6],d5
    cmp.w #FileSelector::UP,d5
    bne GoDown
    move.w d7,d0
    subq.w #1,d0
    bra TestIfFirst
    GoDown:
    move.w d7,d0
    addq.w #1,d0
    TestIfFirst:
    move.w d0,d4
    tst.w d4
    bge TestIfLast
    addq.w #1,d4
    TestIfLast:
    move.w d6,d0
    sub.w d4,d0
    cmp.w #9,d0
    bge TestIfScrolls
    subq.w #1,d4
    TestIfScrolls:
    cmp.w #9,d6
    ble StayThere
    move.w d4,d0
    bra Return
    StayThere:
    move.w d7,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Puts nine names of the list into the dialog's lines, and sets the slider's place and height. The lines are no longer
;; inverted. Nothing is drawn.
;; In: a7 = the stack, with the return address, the tree, and two words: the first name's number, and how many names
;;   there are
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc ShowLines
    .enum Frame
        TEXT_LENGTH = -$A
        TEXT = -6
        TRACK_HEIGHT = -2
        TREE = 8
        FIRST = $C
        COUNT = $E
    .endenum
    ; D3: the slider's height. D4: its place. D5: how many lines get a name. D6: the line, from 0 on. D7: the tree.
    link a6,#-$A
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::FIRST,a6],d0
    sub.w d0,[a7]
    move.w #9,-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d5
    clr.w d6
    bra.w TestIfDone
    NextLine:
    cmp.w d5,d6
    bge NoName
    movea.l [SelectorPlaces],a0
    movea.w d6,a1
    adda.w [Frame::FIRST,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    move.l [0,a0,a1.l],d0
    add.l [SelectorNames],d0
    move.l d0,[a7]
    move.l #SelectorText,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorLine + 1,[a7]
    move.l #SelectorText + 1,-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    move.b [SelectorText],[SelectorLine]
    bra SetLine
    NoName:
    move.b #' ',[SelectorLine]
    clr.b [SelectorLine + 1]
    SetLine:
    move.l a6,[a7]
    addi.l #Frame::TEXT_LENGTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TEXT,[a7]
    move.l #SelectorLine,-[a7]
    move.w d6,-[a7]
    addi.w #FileSelector::FIRST_LINE,[a7]
    move.l d7,-[a7]
    CallGem SetFieldText
    adda.l #14,a7
    movea.l d7,a0
    move.w d6,d1
    add.w #FileSelector::FIRST_LINE,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    addq.w #1,d6
    TestIfDone:
    cmp.w #9,d6
    blt.w NextLine

    ; The slider is as high as the part of the names that can be seen, but at least half a line's height.
    clr.w d4
    movea.l d7,a0
    adda.l #FileSelector::TRACK * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w [a0],d3
    move.w d3,[Frame::TRACK_HEIGHT,a6]
    cmpi.w #9,[Frame::COUNT,a6]
    ble SetSlider
    move.w [Frame::COUNT,a6],[a7]
    move.w d3,-[a7]
    move.w #9,-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d3
    move.w d3,[a7]
    move.w [BoxHeight],d0
    ext.l d0
    divs #2,d0
    move.w d0,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d3
    move.w [Frame::COUNT,a6],[a7]
    addi.w #-9 & $FFFF,[a7]
    move.w [Frame::TRACK_HEIGHT,a6],-[a7]
    move.w d3,d0
    sub.w d0,[a7]
    move.w [Frame::FIRST,a6],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d4
    SetSlider:
    movea.l d7,a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::Y,a0
    move.w d4,[a0]
    movea.l d7,a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w d3,[a0]
    moveq #1,d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Draws a line of the list selected or not selected.
;; In: a7 = the stack, with the return address and two words: the line from 1 on, or 0 for none, and the <ObjectState>
;; Uses: d0-d2, a0-a2
.proc InvertLine
    .enum Frame
        LINE = 8
        STATE = $A
    .endenum
    link a6,#-4
    tst.w [Frame::LINE,a6]
    beq Return
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::STATE,a6],-[a7]
    move.w [Frame::LINE,a6],-[a7]
    .else
    move.l [Frame::LINE,a6],-[a7]
    .endif
    addi.w #FileSelector::FIRST_LINE - 1,[a7]
    move.l [SelectorTree],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    Return:
    ReturnGem 0
.endproc

;; Moves the list by some lines, and draws it: what stays in it is moved on the screen, and only the rest is drawn anew.
;; The selected line no longer is.
;; In: a7 = the stack, with the return address, the tree, the address of the selected line's number, a word, which
;;   becomes 0 when the list moves, and four words: the first name's number, how many names there are, the arrow's
;;   object, and how many times the list moves by a line
;; Out: d0 = the new number of the first name
;; Uses: d1-d2, a0-a2
.proc ScrollLines
    .enum Frame
        OLD_CLIP = -$12
        AREA = -$A
        LINE_HEIGHT = -2
        TREE = 8
        SELECTED = $C
        FIRST = $10
        COUNT = $12
        ARROW = $14
        TIMES = $16
    .endenum
    link a6,#-$12
    movem.l d3-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    movea.l [Frame::SELECTED,a6],a5
    move.w [Frame::FIRST,a6],d5
    clr.w d6
    bra TestIfMoved
    Next:
    .if TOS_VERSION < $102
    move.w [Frame::ARROW,a6],[a7]
    move.w [Frame::COUNT,a6],-[a7]
    .else
    move.l [Frame::COUNT,a6],-[a7]
    .endif
    move.w d5,-[a7]
    CallGem StepFirstLine
    .if TOS_VERSION < $102
    addq.l #4,a7
    .else
    addq.l #6,a7
    .endif
    move.w d0,d5
    addq.w #1,d6
    TestIfMoved:
    cmp.w [Frame::TIMES,a6],d6
    blt Next
    move.w d5,d4
    sub.w [Frame::FIRST,a6],d4
    tst.w d4
    beq.w Return
    move.w d5,[Frame::FIRST,a6]
    clr.w [a7]
    move.w [a5],-[a7]
    CallGem InvertLine
    addq.l #2,a7
    clr.w [a5]
    .if TOS_VERSION < $102
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::FIRST,a6],-[a7]
    .else
    move.l [Frame::FIRST,a6],-[a7]
    .endif
    move.l d7,-[a7]
    CallGem ShowLines
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w #FileSelector::FIRST_LINE,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea, GetObjectArea2
    addq.l #6,a7
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[Frame::LINE_HEIGHT,a6]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    muls #9,d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    tst.w d4
    ble GoUp
    cmp.w #9,d4
    bge AllLines
    moveq #9,d0
    sub.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    .else
    move.l [Frame::AREA + Rectangle::Y,a6],-[a7]
    .endif
    move.w [Frame::AREA,a6],-[a7]
    move.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    add.w d0,[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w #3,-[a7]
    CallGem CopyOnScreen
    adda.l #12,a7
    moveq #9,d0
    sub.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    add.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    bra DownDone
    AllLines:
    move.w [Frame::LINE_HEIGHT,a6],d0
    muls #9,d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    DownDone:
    bra DrawThem
    GoUp:
    move.w d4,d0
    neg.w d0
    move.w d0,d4
    cmp.w #9,d4
    bge AllLinesUp
    moveq #9,d0
    sub.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    add.w d0,[a7]
    move.w [Frame::AREA,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    .else
    move.l [Frame::AREA,a6],-[a7]
    .endif
    move.w #3,-[a7]
    CallGem CopyOnScreen
    adda.l #12,a7
    move.w d4,d0
    muls [Frame::LINE_HEIGHT,a6],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    bra DrawThem
    AllLinesUp:
    move.w [Frame::LINE_HEIGHT,a6],d0
    muls #9,d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    DrawThem:
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.w #8,[a7]
    move.w #FileSelector::LIST,-[a7]
    move.l d7,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    move.w #8,[a7]
    move.w #FileSelector::TRACK,-[a7]
    move.l d7,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    Return:
    move.w [Frame::FIRST,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Reads a folder and shows its names from the first one on, with the pattern above the list.
;; In: a7 = the stack, with the return address, the address of the text in the list's title, the path with its pattern,
;;   the pattern, the tree, and the address for the number of names, a word
;; Uses: d0-d2, a0-a2
.proc ShowSelectorFolder
    .enum Frame
        PART = -4
        TITLE = 8
        PATH = $C
        PATTERN = $10
        TREE = $14
        COUNT = $18
    .endenum
    link a6,#-8
    move.w #8,[a7]
    move.w #FileSelector::PATH,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    move.l [Frame::COUNT,a6],[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem ReadSelectorFolder
    addq.l #8,a7
    movea.l [Frame::COUNT,a6],a0
    move.w [a0],[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ShowLines
    addq.l #6,a7
    move.b #' ',[SelectorLine]
    move.l #SelectorLine + 1,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #SelectorLine + 1,[a7]
    move.l #EmptyLine,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l #SelectorLine,[a7]
    move.l [Frame::TITLE,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorParts,[Frame::PART,a6]
    bra TestIfDone
    DrawPart:
    move.w #8,[a7]
    movea.l [Frame::PART,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    addq.l #1,[Frame::PART,a6]
    TestIfDone:
    movea.l [Frame::PART,a6],a0
    tst.b [a0]
    bne DrawPart
    ReturnGem 0
.endproc

;; Has the user choose a file: the AES's `fsel_input`.
;;
;; <RunDialog> comes back with every click on an object of the list or its slider, and after handling it the dialog goes
;; on. OK and Cancel always end it. When the path has been changed, the new one is still read first, which makes OK
;; normal again, so that the button's word is then 0 as for Cancel. The path is copied to its field without a look at
;; its length.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, and the address for the button, a
;;   word
;; Out: d0 = 1, or 0 when there isn't enough memory. The path and the name are what was chosen, and the button's word is
;;   1 for OK and 0 for Cancel.
;; Uses: d1-d2, a0-a2
.proc RunFileSelector
    .enum Frame
        LOCALS = -$2E
        DRAWS_NAME = -$2E
        READS_FOLDER = -$2C
        GOES_ON = -$2A
        IS_DOUBLE = -$28
        TITLE_LENGTH = -$26
        PATH_LENGTH = -$24
        NAME_LENGTH = -$22
        TITLE_TEXT = -$20
        NAME_TEXT = -$1C
        PATH_TEXT = -$18
        SLIDER_Y = -$10
        SLIDER_X = -$E
        LINE = -$C
        MOUSE_Y = -$A
        MOUSE_X = -8
        NAMES = -6
        FIRST = -4
        PATH = 8
        NAME = $C
        BUTTON = $10
    .endenum
    ; D4: the tree. D5: the line that was clicked. D6: how many lines the list moves. D7: the object. A3: <GemData>. A4,
    ; A5: the patterns in the two paths.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l #GemData,a3
    move.l #100 * 16,[a7]
    CallGem CallMalloc
    move.l d0,[SelectorNames]
    tst.l [SelectorNames]
    bne TakePlaces
    clr.w d0
    bra.w Answer
    TakePlaces:
    move.l #100 * 4,[a7]
    CallGem CallMalloc
    move.l d0,[SelectorPlaces]
    tst.l [SelectorPlaces]
    bne TakeMatch
    move.l [SelectorNames],[a7]
    CallGem CallMfree, CallMfree2
    clr.w d0
    bra.w Answer
    TakeMatch:
    move.l #256,[a7]
    CallGem CallMalloc
    move.l d0,[SelectorMatch]
    tst.l [SelectorMatch]
    bne FillIn
    move.l [SelectorNames],[a7]
    CallGem CallMfree, CallMfree2
    move.l [SelectorPlaces],[a7]
    CallGem CallMfree, CallMfree2
    clr.w d0
    bra.w Answer
    FillIn:
    move.l [SelectorTree],d4
    move.l a6,[a7]
    addi.l #Frame::TITLE_LENGTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TITLE_TEXT,[a7]
    move.l #ListTitle,-[a7]
    move.w #FileSelector::PATTERN,-[a7]
    move.l d4,-[a7]
    CallGem SetFieldText
    adda.l #14,a7
    move.l a6,[a7]
    addi.l #Frame::PATH_LENGTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH_TEXT,[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #FileSelector::PATH,-[a7]
    move.l d4,-[a7]
    CallGem SetFieldText
    adda.l #14,a7
    move.l [Frame::NAME,a6],[a7]
    move.l #SelectorLine,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorText,[a7]
    move.l #SelectorLine,-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::NAME_LENGTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME_TEXT,[a7]
    move.l #SelectorText,-[a7]
    move.w #FileSelector::NAME,-[a7]
    move.l d4,-[a7]
    CallGem SetFieldText
    adda.l #14,a7
    move.l #SelectorArea,[a7]
    CallGem SetDrawingArea
    move.l #SelectorArea,[a7]
    move.l #CenterArea,-[a7]
    clr.w -[a7]
    CallGem PrepareDialog
    addq.l #6,a7

    ; It starts as if the path had been typed in.
    clr.b [GemMemory::SEARCH_PATH,a3]
    move.w #1,[a7]
    clr.w -[a7]
    move.l d4,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    clr.w [Frame::LINE,a6]
    clr.w [Frame::DRAWS_NAME,a6]
    moveq #1,d0
    move.w d0,[Frame::READS_FOLDER,a6]
    move.w d0,[Frame::GOES_ON,a6]
    bra.w TestIfDone
    NextEvent:
    ; When the path was changed, the dialog waits for nothing until the folder is read.
    tst.w [Frame::READS_FOLDER,a6]
    beq RunIt
    clr.w d0
    bra TestPath
    RunIt:
    move.w #3,[a7]
    move.l d4,-[a7]
    CallGem RunDialog
    addq.l #4,a7
    TestPath:
    move.w d0,d7
    move.l a6,[a7]
    addi.l #Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::MOUSE_X,[a7]
    CallGem GetMousePlace, GetMousePlace3
    addq.l #4,a7
    move.l [Frame::PATH_TEXT,a6],[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem CopyText
    addq.l #4,a7
    move.w d0,[Frame::PATH_LENGTH,a6]
    move.l a3,[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH_PATH,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne.w PathDone
    clr.w [a7]
    move.w [Frame::LINE,a6],-[a7]
    CallGem InvertLine
    addq.l #2,a7

    ; OK and Cancel become normal again when the path was changed.
    cmp.w #FileSelector::OK,d7
    beq Deselect
    cmp.w #FileSelector::CANCEL,d7
    bne ReadIt
    Deselect:
    move.w #1,[a7]
    clr.w -[a7]
    move.w d7,-[a7]
    move.l d4,-[a7]
    CallGem ChangeObject
    addq.l #8,a7

    ; The path is kept in <GemMemory::SEARCH_PATH> to see when it changes, with its pattern. In <GemMemory::SEARCH> the
    ; pattern is replaced by `*.*`.
    ReadIt:
    move.l a3,[a7]
    addi.l #GemMemory::SEARCH_PATH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a3,d0
    move.w [Frame::PATH_LENGTH,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::SEARCH_PATH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH_PATH,[a7]
    CallGem FindPattern
    addq.l #4,a7
    movea.l d0,a4
    move.l a3,[a7]
    addi.l #GemMemory::SEARCH_PATH,[a7]
    move.l [Frame::PATH_TEXT,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l a3,d0
    move.w [Frame::PATH_LENGTH,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem FindPattern
    addq.l #4,a7
    movea.l d0,a5
    move.l a5,[a7]
    move.l #AllNamesPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::NAMES,[a7]
    move.l d4,-[a7]
    move.l a4,-[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l [Frame::TITLE_TEXT,a6],-[a7]
    CallGem ShowSelectorFolder
    adda.l #16,a7
    clr.w d0
    move.w d0,[Frame::LINE,a6]
    move.w d0,[Frame::FIRST,a6]
    clr.w [Frame::READS_FOLDER,a6]
    PathDone:
    clr.w d6
    move.w d7,d0
    and.w #$8000,d0
    bne IsDouble
    clr.w d0
    bra ChooseObject
    IsDouble:
    moveq #1,d0
    ChooseObject:
    move.w d0,[Frame::IS_DOUBLE,a6]
    and.w #$7FFF,d7
    move.w d7,d0
    bra.w GoToRoutine

    ; OK and Cancel.
    Leave:
    clr.w [Frame::GOES_ON,a6]
    bra.w TestIfPathChanged

    ; An arrow.
    GoOne:
    moveq #1,d6
    bra.w TestIfPathChanged

    ; What the slider moves in: up or down by nine lines, as the mouse is above or below the slider.
    GoPage:
    move.l a6,[a7]
    addi.l #Frame::SLIDER_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SLIDER_X,[a7]
    move.w #FileSelector::SLIDER,-[a7]
    move.l d4,-[a7]
    CallGem FindObjectPlace
    adda.l #10,a7
    move.w [Frame::MOUSE_Y,a6],d0
    cmp.w [Frame::SLIDER_Y,a6],d0
    bgt IsBelow
    moveq #FileSelector::UP,d0
    bra StepPage
    IsBelow:
    moveq #FileSelector::DOWN,d0
    StepPage:
    move.w d0,d7
    moveq #9,d6
    bra.w TestIfPathChanged

    ; The slider.
    MoveSlider:
    move.w #1,[a7]
    CallGem TakeMouse
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w #FileSelector::SLIDER,-[a7]
    move.w #FileSelector::TRACK,-[a7]
    .else
    move.l #FileSelector::TRACK << 16 | FileSelector::SLIDER,-[a7]
    .endif
    move.l d4,-[a7]
    CallGem DragObject
    addq.l #8,a7
    move.w d0,d6
    clr.w [a7]
    CallGem TakeMouse
    move.w #1000,[a7]
    move.w [Frame::NAMES,a6],-[a7]
    addi.w #-9 & $FFFF,[a7]
    move.w d6,-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,-[a7]
    move.w [Frame::FIRST,a6],d0
    sub.w [a7]+,d0
    move.w d0,d6
    tst.w d6
    blt IsUpward
    moveq #FileSelector::UP,d7
    bra SliderDone
    IsUpward:
    moveq #FileSelector::DOWN,d7
    move.w d6,d0
    neg.w d0
    move.w d0,d6
    SliderDone:
    bra.w TestIfPathChanged

    ; A line of the list.
    HandleLine:
    move.w d7,d5
    add.w #-(FileSelector::FIRST_LINE - 1) & $FFFF,d5
    tst.w [Frame::LINE,a6]
    beq InvertIt
    cmp.w [Frame::LINE,a6],d5
    beq InvertIt
    clr.w [a7]
    move.w [Frame::LINE,a6],-[a7]
    CallGem InvertLine
    addq.l #2,a7
    InvertIt:
    cmp.w [Frame::LINE,a6],d5
    beq TestSelectorLine
    move.w d5,[Frame::LINE,a6]
    move.w #1,[a7]
    move.w [Frame::LINE,a6],-[a7]
    CallGem InvertLine
    addq.l #2,a7
    TestSelectorLine:
    move.l #SelectorLine,[a7]
    move.w d7,-[a7]
    move.l d4,-[a7]
    .if TOS_VERSION < $102
    CallGem ReadDialogText
    .else
    CallGem GetDialogText, GetDialogText2
    .endif
    addq.l #6,a7

    ; A file's name goes to the field for the name, and a double click also stands for one on OK. Behind a 7 is a
    ; folder, which goes into the path.
    cmpi.b #' ',[SelectorLine]
    bne UseSelectorText
    move.w #1,[Frame::DRAWS_NAME,a6]
    tst.w [Frame::IS_DOUBLE,a6]
    beq FileDone
    clr.w [Frame::GOES_ON,a6]
    FileDone:
    bra LineDone
    UseSelectorText:
    move.l a3,d0
    move.w [Frame::PATH_LENGTH,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem FindPattern
    addq.l #4,a7
    movea.l d0,a5
    move.l #SelectorText,[a7]
    move.l a5,-[a7]
    subq.l #1,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    move.l #SelectorLine + 1,-[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a5,[a7]
    move.l #SelectorText,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.w #1,[Frame::READS_FOLDER,a6]
    LineDone:
    bra.w TestIfPathChanged

    ; The box that leads to the folder above.
    GoToParent:
    move.l a3,d0
    move.w [Frame::PATH_LENGTH,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem FindPathEnd
    addq.l #4,a7
    movea.l d0,a5
    movea.l a5,a4
    movea.l a5,a0
    cmpi.b #BACKSLASH,[a0]
    move sr,d0
    subq.l #1,a5
    move d0,ccr
    bne ParentDone
    move.w #1,[Frame::READS_FOLDER,a6]
    cmpi.b #':',[a5]
    beq ParentDone
    move.l a5,[a7]
    move.l a3,-[a7]
    addi.l #GemMemory::SEARCH,[a7]
    CallGem FindPathEnd
    addq.l #4,a7
    movea.l d0,a5
    cmpi.b #BACKSLASH,[a5]
    bne ParentDone
    move.l a5,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ParentDone:
    bra TestIfPathChanged

    ; The pattern above the list.
    ReadPath:
    move.w #1,[Frame::READS_FOLDER,a6]
    bra TestIfPathChanged
    GoToRoutine:
    subq.w #FileSelector::CLOSE,d0
    cmp.w #FileSelector::CANCEL - FileSelector::CLOSE,d0
    bhi TestIfPathChanged
    asl.w #2,d0
    movea.w d0,a0
    adda.l #SelectorRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Ignore:
    TestIfPathChanged:
    tst.w [Frame::READS_FOLDER,a6]
    beq TestIfNameChanged
    move.l a3,[a7]
    addi.l #GemMemory::SEARCH,[a7]
    move.l [Frame::PATH_TEXT,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    clr.b [GemMemory::SEARCH_PATH,a3]
    clr.b [SelectorLine + 1]
    move.w #1,[Frame::DRAWS_NAME,a6]
    TestIfNameChanged:
    tst.w [Frame::DRAWS_NAME,a6]
    beq TestIfScrolls
    move.l #SelectorLine + 1,[a7]
    move.l [Frame::NAME_TEXT,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.w #8,[a7]
    move.w #FileSelector::NAME,-[a7]
    move.l d4,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    tst.w [Frame::GOES_ON,a6]
    bne NameDrawn
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #FileSelector::OK,-[a7]
    .else
    move.l #FileSelector::OK << 16 | 1,-[a7]
    .endif
    move.l d4,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    NameDrawn:
    clr.w [Frame::DRAWS_NAME,a6]
    TestIfScrolls:
    tst.w d6
    beq TestIfDone
    move.w d6,[a7]
    move.w d7,-[a7]
    move.w [Frame::NAMES,a6],-[a7]
    move.w [Frame::FIRST,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LINE,[a7]
    move.l d4,-[a7]
    CallGem ScrollLines
    adda.l #14,a7
    move.w d0,[Frame::FIRST,a6]
    TestIfDone:
    tst.w [Frame::GOES_ON,a6]
    bne.w NextEvent
    move.l [Frame::PATH_TEXT,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l [Frame::NAME_TEXT,a6],[a7]
    move.l #SelectorLine,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorText,[a7]
    move.l #SelectorLine,-[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l #SelectorText,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #SelectorArea,[a7]
    move.l #CenterArea,-[a7]
    move.w #3,-[a7]
    CallGem PrepareDialog
    addq.l #6,a7
    move.l [Frame::BUTTON,a6],-[a7]
    .if TOS_VERSION < $102
    move.w #FileSelector::CANCEL,-[a7]
    move.w #FileSelector::OK,-[a7]
    .else
    move.l #FileSelector::OK << 16 | FileSelector::CANCEL,-[a7]
    .endif
    move.l d4,-[a7]
    CallGem TakeSelection
    addq.l #8,a7
    movea.l [a7]+,a0
    move.w d0,[a0]
    cmp.w #-1,d0
    bne PutBack
    movea.l [Frame::BUTTON,a6],a0
    clr.w [a0]
    PutBack:
    move.l [SelectorMatch],[a7]
    CallGem CallMfree, CallMfree2
    move.l [SelectorPlaces],[a7]
    CallGem CallMfree, CallMfree2
    move.l [SelectorNames],[a7]
    CallGem CallMfree, CallMfree2
    moveq #1,d0
    Answer:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
