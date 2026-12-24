; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE AES'S WINDOWS
;;
;; The windows with their borders, the order they lie in, and the pieces of each that are visible. Tos.AesWindows.asm
;; has the later versions'. Tos.asm describes the system as a whole.

;; Takes the links out of the objects of a tree.
;; In: a7 = the stack, with the return address, the number of the objects, a word, and the tree
;; Uses: d0-d2, a0-a2
.proc ClearTree
    .enum Frame
        COUNT = 8
        TREE = $A
    .endenum
    ; D7: the count.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::COUNT,a6],d7
    bra TestIfDone
    NextObject:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    moveq #-1,d0
    move.w d0,[ScreenObject::LAST,a0]
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w d0,[ScreenObject::FIRST,a1]
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w d0,[a1]
    TestIfDone:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne NextObject
    ReturnGem SAVED_D7
.endproc

;; Puts an object into another one, behind those that are in it. With a -1 for one of the two it does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
.proc AppendObject
    .enum Frame
        TREE = 8
        PARENT = $C
        OBJECT = $E
    .endenum
    ; D5: the last. D6: the object. D7: the parent.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::PARENT,a6],d7
    move.w [Frame::OBJECT,a6],d6
    cmp.w #-1,d7
    beq Return
    cmp.w #-1,d6
    beq Return
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w d7,[a0]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w [ScreenObject::LAST,a0],d5
    cmp.w #-1,d5
    bne LinkLast
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w d6,[ScreenObject::FIRST,a0]
    bra SetLast
    LinkLast:
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w d6,[a0]
    SetLast:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w d6,[ScreenObject::LAST,a0]
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Makes the record of a new window. Its name, its information line and its rectangles aren't set.
;; In: a7 = the stack, with the return address, the <ProcessRecord> of its program, and the window and its parts,
;;   <WindowPart>, two words
;; Uses: d0-d2, a0-a2
.proc StartWindowRecord
    .enum Frame
        PROCESS = 8
        WINDOW = $C
        PARTS = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d0
    muls #WindowRecord::SIZE,d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::WINDOWS,a5
    move.l [Frame::PROCESS,a6],[WindowRecord::PROCESS,a5]
    ori.w #1,[a5]
    move.w [Frame::PARTS,a6],[WindowRecord::PARTS,a5]
    clr.w d0
    move.w d0,[WindowRecord::SLIDER_Y,a5]
    move.w d0,[WindowRecord::SLIDER_X,a5]
    moveq #-1,d0
    move.w d0,[WindowRecord::SLIDER_HEIGHT,a5]
    move.w d0,[WindowRecord::SLIDER_WIDTH,a5]
    ReturnGem SAVED_A5
.endproc

;; Tells the address of one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, <WindowPlace>, and the window, two words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
.proc FindWindowPlace
    .enum Frame
        PLACE = 8
        WINDOW = $A
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::PLACE,a6],d0
    bra Choose
    Now:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #WindowObjects,d0
    add.l #ScreenObject::X,d0
    bra Return
    bra Return
    Before:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::WINDOWS + WindowRecord::AREA_BEFORE,d0
    bra Return
    bra Return
    Work:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::WINDOWS + WindowRecord::WORK_AREA,d0
    bra Return
    bra Return
    Full:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::WINDOWS + WindowRecord::FULL_AREA,d0
    bra Return
    bra Return
    .if TOS_VERSION < $102
    UnusedBranch:
    bra Return
    .endif
    Choose:
    cmp.w #WindowPlace::WITH_SHADOW,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #PlaceRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    ReturnGem SAVED_D7
.endproc

;; Copies one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, <WindowPlace>, and the window, two words, and the address for
;;   the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc GetWindowPlace
    .enum Frame
        PLACE = 8
        WINDOW = $A
        ANSWER = $C
    .endenum
    ; D7: the place.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::PLACE,a6],d7
    movea.l [Frame::ANSWER,a6],a5
    move.l a5,[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    move.w d7,-[a7]
    CallGem FindWindowPlace
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    cmp.w #WindowPlace::WITH_SHADOW,d7
    bne Return
    tst.w [Rectangle::WIDTH,a5]
    beq Return
    tst.w [Rectangle::HEIGHT,a5]
    beq Return
    addq.w #2,[Rectangle::WIDTH,a5]
    addq.w #2,[Rectangle::HEIGHT,a5]
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Sets one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, <WindowPlace>, and the window, two words, and the address of
;;   the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc SetWindowPlace
    .enum Frame
        PLACE = 8
        WINDOW = $A
        AREA = $C
    .endenum
    link a6,#-4
    .if TOS_VERSION < $102
    move.w [Frame::WINDOW,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    CallGem FindWindowPlace
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.l d0,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Puts an object with nothing in it into <BorderObjects>.
;; In: a7 = the stack, with the return address, the object that is to contain it and the object, two words,
;;   <WindowObject>, and its rectangle
;; Uses: d0-d2, a0-a2
.proc PlaceBorder
    .enum Frame
        PARENT = 8
        OBJECT = $A
        AREA = $C
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::OBJECT,a6],d7
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #BorderObjects,d0
    move.l d0,[a7]
    addi.l #ScreenObject::X,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #BorderObjects,d0
    movea.l d0,a0
    moveq #-1,d0
    move.w d0,[ScreenObject::LAST,a0]
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l #BorderObjects,d1
    movea.l d1,a1
    move.w d0,[ScreenObject::FIRST,a1]
    move.w d7,[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l #BorderObjects,-[a7]
    CallGem AppendObject
    addq.l #6,a7
    ReturnGem SAVED_D7
.endproc

;; Puts an object into <BorderObjects> that is as wide or as high as a bar.
;; In: a7 = the stack, with the return address, and nine words: 1 for the bar at the right or 0 for the one at the
;;   bottom, the object that is to contain it, the object, its place in the bar at the right, its place in the one at
;;   the bottom, its width at the bottom, and its height at the right
;; Uses: d0-d2, a0-a2
.proc PlaceInBar
    .enum Frame
        IS_DOWN = 8
        PARENT = $A
        OBJECT = $C
        PLACE_DOWN = $E
        X_ACROSS = $12
        Y_ACROSS = $14
        WIDTH = $16
        HEIGHT = $18
    .endenum
    ; D6: the object. D7: the parent.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::PARENT,a6],d7
    move.w [Frame::OBJECT,a6],d6
    tst.w [Frame::IS_DOWN,a6]
    beq PlaceAcross
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [BoxWidth],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::PLACE_DOWN + 2,a6],-[a7]
    move.w [Frame::PLACE_DOWN,a6],-[a7]
    .else
    move.l [Frame::PLACE_DOWN,a6],-[a7]
    .endif
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    bra Return
    PlaceAcross:
    move.w [BoxHeight],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y_ACROSS,a6],-[a7]
    .else
    move.l [Frame::Y_ACROSS,a6],-[a7]
    .endif
    move.w [Frame::X_ACROSS,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Draws a tree wherever a window can be seen, within the given rectangle.
;; In: a7 = the stack, with the return address, the window, a word, the tree, the object to draw and how many levels
;;   below it, two words, and the address of a <Rectangle> to keep to, or 0
;; Uses: d0-d2, a0-a2
.proc DrawInWindow
    .enum Frame
        LOCALS = -8
        PIECE = -8
        WINDOW = 8
        TREE = $A
        OBJECT = $E
        DEPTH = $10
        AREA = $12
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    movea.l [Frame::AREA,a6],a5
    tst.w [StopsWindows]
    bne NothingToDo
    cmp.w #-1,d7
    bne TestArea
    NothingToDo:
    moveq #1,d0
    bra Return
    TestArea:
    move.l a5,d0
    beq TakeAll
    move.l a5,[a7]
    move.l #DesktopArea,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    bra FindPiece
    TakeAll:
    movea.l #DesktopArea,a5
    FindPiece:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    movea.l [GemMemory::WINDOWS + WindowRecord::VISIBLE,a0],a4
    bra TestIfDone
    DrawPiece:
    move.l a6,[a7]
    subq.l #-Frame::PIECE,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::PIECE,[a7]
    move.l a5,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq NextPiece
    move.l a6,[a7]
    subq.l #-Frame::PIECE,[a7]
    CallGem SetDrawingArea
    .if TOS_VERSION < $102
    move.w [Frame::DEPTH,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    NextPiece:
    movea.l [a4],a4
    TestIfDone:
    move.l a4,d0
    bne DrawPiece
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws what is behind the windows, the program's tree or a plain area. It makes the rectangle that it is given 2
;; pixels wider and higher, for a window's shadow.
;; In: a7 = the stack, with the return address and the address of a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc DrawDesktop
    .enum Frame
        AREA = 8
    .endenum
    ; D5: the object. D6: the depth. D7: the tree.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    tst.l [OwnDesktop]
    beq PlainDesktop
    move.l [OwnDesktop],d7
    moveq #8,d6
    move.w [OwnDesktopObject],d5
    bra DrawIt
    PlainDesktop:
    move.l [WindowTree],d7
    clr.w d6
    clr.w d5
    DrawIt:
    addq.w #2,[Rectangle::WIDTH,a5]
    addq.w #2,[Rectangle::HEIGHT,a5]
    move.l a5,[a7]
    move.w d6,-[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    clr.w -[a7]
    CallGem DrawInWindow
    adda.l #10,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws the borders of a window where it can be seen. From TOS 1.02 on, the window on top is always drawn whole.
;; In: a7 = the stack, with the return address, and four words: the window, the object to draw, <WindowObject>, how many
;;   levels below it, and 1 to draw all of the window or 0 to keep to the rectangle of <SetDrawingArea>, 2 pixels wider
;;   and higher
;; Uses: d0-d2, a0-a2
.proc DrawWindow
    .enum Frame
        LOCALS = -8
        AREA = -8
        WINDOW = 8
        OBJECT = $A
        DEPTH = $C
        DRAWS_ALL = $E
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w [Frame::WINDOW,a6],d7
    .if TOS_VERSION >= $102
    cmp.w [TopWindow],d7
    beq TakeWholeWindow
    .endif
    tst.w [Frame::DRAWS_ALL,a6]
    beq TakeDrawingArea
    TakeWholeWindow:
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WITH_SHADOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    bra DrawIt
    TakeDrawingArea:
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    addq.w #2,[Frame::AREA + 4,a6]
    addq.w #2,[Frame::AREA + 6,a6]
    DrawIt:
    move.w d7,[a7]
    CallGem BuildBorders
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::DEPTH,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    move.l [BorderTree],-[a7]
    move.w d7,-[a7]
    CallGem DrawInWindow
    adda.l #10,a7
    ReturnGem SAVED_D7
.endproc

;; Sets a window's title or its information line, and draws it.
;; In: a7 = the stack, with the return address, the window, the object, <WindowObject::TITLE> or <WindowObject::INFO>,
;;   two words, and the text's address
;; Uses: d0-d2, a0-a2
.proc SetWindowText
    .enum Frame
        WINDOW = 8
        OBJECT = $A
        TEXT = $C
    .endenum
    ; D5: the text. D6: the object. D7: the window.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.l [Frame::TEXT,a6],d5
    cmp.w #3,d6
    bne SetInfoText
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l d5,d0
    move.l d0,[GemMemory::WINDOWS + WindowRecord::NAME,a0]
    move.l d0,[TitleText]
    bra DrawIt
    SetInfoText:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l d5,d0
    move.l d0,[GemMemory::WINDOWS + WindowRecord::INFO,a0]
    move.l d0,[InfoText]
    DrawIt:
    move.w #1,[a7]
    move.w #8,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells where a slider is in its track.
;; In: a7 = the stack, with the return address; five words: 1 for the bar at the right or 0 for the one at the bottom,
;;   the track's length, the slider's place and its size, both 0 to 1000, with -1 for the smallest size, and the
;;   smallest size in pixels; and two addresses for the <Rectangle>, the first for the bar at the right and the second
;;   for the one at the bottom
;; Uses: d0-d2, a0-a2
.proc PlaceSlider
    .enum Frame
        IS_DOWN = 8
        LENGTH = $A
        PLACE = $C
        SIZE = $E
        SMALLEST = $10
        DOWN_ANSWER = $12
        ACROSS_ANSWER = $16
    .endenum
    ; D7: the track's length. D6: the slider's place. D5: its size, and D4: the smallest one.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.w [Frame::LENGTH,a6],d7
    move.w [Frame::PLACE,a6],d6
    move.w [Frame::SIZE,a6],d5
    move.w [Frame::SMALLEST,a6],d4
    cmp.w #-1,d5
    bne ScaleSize
    move.w d4,d5
    bra ScalePlace
    ScaleSize:
    move.w #WHOLE_SLIDER,[a7]
    move.w d7,-[a7]
    move.w d5,-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[a7]
    move.w d4,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d5
    ScalePlace:
    move.w #WHOLE_SLIDER,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w d5,d0
    sub.w d0,[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d6
    tst.w [Frame::IS_DOWN,a6]
    beq PlaceAcross
    move.w d5,[a7]
    move.w [BoxWidth],-[a7]
    move.w d6,-[a7]
    clr.w -[a7]
    move.l [Frame::DOWN_ANSWER,a6],-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    bra Return
    PlaceAcross:
    move.w [BoxHeight],[a7]
    move.w d5,-[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    move.l [Frame::ACROSS_ANSWER,a6],-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Puts a bar with two arrows and a slider into <BorderObjects>. For another window than the one on top it stays empty.
;; In: a7 = the stack, with the return address, and nine words: the window's parts, <WindowPart>, whether it is on top,
;;   the bar, <WindowObject::BAR_Y> or <WindowObject::BAR_X>, the slider's place and its size, and the bar's rectangle
;; Uses: d0-d2, a0-a2
.proc BuildBar
    .enum Frame
        LOCALS = -$14
        LENGTH = -$14
        SMALLEST = -$10
        TRACK = -$E
        SECOND_ARROW = -$C
        SLIDER_PART = -$A
        SECOND_PART = -8
        FIRST_PART = -6
        SLIDER = -4
        IS_DOWN = -2
        PARTS = 8
        IS_TOP = $A
        BAR = $C
        PLACE = $E
        SIZE = $10
        AREA = $12
    .endenum
    ; D7, D6, D5 and D4: the bar's rectangle, and then what is left of it for the track. D3: the first arrow.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.w [Frame::AREA,a6],d7
    move.w [Frame::AREA + 2,a6],d6
    move.w [Frame::AREA + 4,a6],d5
    move.w [Frame::AREA + 6,a6],d4
    cmpi.w #WindowObject::BAR_Y,[Frame::BAR,a6]
    beq IsAtRight
    clr.w d0
    bra SetDirection
    IsAtRight:
    moveq #1,d0
    SetDirection:
    move.w d0,[Frame::IS_DOWN,a6]
    tst.w [Frame::IS_DOWN,a6]
    beq PrepareAcross
    move.w #WindowPart::UP_ARROW,[Frame::FIRST_PART,a6]
    move.w #WindowPart::DOWN_ARROW,[Frame::SECOND_PART,a6]
    move.w #WindowPart::SLIDER_Y,[Frame::SLIDER_PART,a6]
    moveq #WindowObject::UP_ARROW,d3
    move.w #WindowObject::DOWN_ARROW,[Frame::SECOND_ARROW,a6]
    move.w #WindowObject::TRACK_Y,[Frame::TRACK,a6]
    move.w [BoxHeight],[Frame::SMALLEST,a6]
    bra PlaceBar
    PrepareAcross:
    move.w #WindowPart::LEFT_ARROW,[Frame::FIRST_PART,a6]
    move.w #WindowPart::RIGHT_ARROW,[Frame::SECOND_PART,a6]
    move.w #WindowPart::SLIDER_X,[Frame::SLIDER_PART,a6]
    moveq #WindowObject::LEFT_ARROW,d3
    move.w #WindowObject::RIGHT_ARROW,[Frame::SECOND_ARROW,a6]
    move.w #WindowObject::TRACK_X,[Frame::TRACK,a6]
    move.w [BoxWidth],[Frame::SMALLEST,a6]
    PlaceBar:
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w [Frame::BAR,a6],-[a7]
    move.w #WindowObject::INSIDE,-[a7]
    move.w [Frame::IS_DOWN,a6],-[a7]
    CallGem PlaceInBar
    adda.l #16,a7
    clr.w d6
    move.w d6,d7
    tst.w [Frame::IS_TOP,a6]
    beq.w Return
    move.w [Frame::PARTS,a6],d0
    and.w [Frame::FIRST_PART,a6],d0
    beq TestSecond
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w d3,-[a7]
    move.w [Frame::BAR,a6],-[a7]
    CallGem PlaceBorder
    adda.l #10,a7

    ; The boxes share their borders, so each takes a pixel less than its size.
    tst.w [Frame::IS_DOWN,a6]
    beq CutLeft
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,d6
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,d4
    bra TestSecond
    CutLeft:
    move.w [BoxWidth],d0
    subq.w #1,d0
    add.w d0,d7
    move.w [BoxWidth],d0
    subq.w #1,d0
    sub.w d0,d5
    TestSecond:
    move.w [Frame::PARTS,a6],d0
    and.w [Frame::SECOND_PART,a6],d0
    beq TestSlider
    move.w [BoxWidth],d0
    subq.w #1,d0
    sub.w d0,d5
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,d4
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w d5,d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w d6,-[a7]
    move.w d4,d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w d7,-[a7]
    move.w [Frame::SECOND_ARROW,a6],-[a7]
    move.w [Frame::BAR,a6],-[a7]
    move.w [Frame::IS_DOWN,a6],-[a7]
    CallGem PlaceInBar
    adda.l #16,a7
    TestSlider:
    move.w [Frame::PARTS,a6],d0
    and.w [Frame::SLIDER_PART,a6],d0
    beq.w Return
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w [Frame::TRACK,a6],-[a7]
    move.w [Frame::BAR,a6],-[a7]
    move.w [Frame::IS_DOWN,a6],-[a7]
    CallGem PlaceInBar
    adda.l #16,a7
    tst.w [Frame::IS_DOWN,a6]
    beq TakeWidth
    move.w d4,d0
    bra PlaceIt
    TakeWidth:
    move.w d5,d0
    PlaceIt:
    move.w d0,[Frame::LENGTH,a6]
    move.l #BorderObjects + 18 * ScreenObject::SIZE + ScreenObject::X,[a7]
    move.l #BorderObjects + 13 * ScreenObject::SIZE + ScreenObject::X,-[a7]
    move.w [Frame::SMALLEST,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::SIZE,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    move.w [Frame::LENGTH,a6],-[a7]
    move.w [Frame::IS_DOWN,a6],-[a7]
    CallGem PlaceSlider
    adda.l #14,a7
    tst.w [Frame::IS_DOWN,a6]
    beq AcrossSlider
    moveq #WindowObject::SLIDER_Y,d0
    bra AddSlider
    AcrossSlider:
    moveq #WindowObject::SLIDER_X,d0
    AddSlider:
    move.w d0,[Frame::SLIDER,a6]
    move.w [Frame::SLIDER,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l #BorderObjects,d0
    movea.l d0,a0
    moveq #-1,d0
    move.w d0,[ScreenObject::LAST,a0]
    move.w [Frame::SLIDER,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l #BorderObjects,d1
    movea.l d1,a1
    move.w d0,[ScreenObject::FIRST,a1]
    move.w [Frame::SLIDER,a6],[a7]
    move.w [Frame::TRACK,a6],-[a7]
    move.l #BorderObjects,-[a7]
    CallGem AppendObject
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Gives the keyboard and the mouse to the program of the window on top, or without a window to that of the desktop.
;; Uses: d0-d2, a0-a2
.proc GiveTopWindowMouse
    .enum Frame
        LOCALS = -8
        AREA = -8
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    cmpi.w #-1,[TopWindow]
    beq TakeDesktop
    move.w [TopWindow],d0
    bra GiveIt
    TakeDesktop:
    clr.w d0
    GiveIt:
    move.w d0,d7
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::PROCESS,a0],-[a7]
    CallGem GiveMouse
    addq.l #4,a7
    ReturnGem SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Makes <BorderObjects> the borders of a window. The boxes to close it and for the full size, the sign in the size box
;; and the bars' contents are only there for the window on top. For window -1 it does nothing.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
.proc BuildBorders
    .enum Frame
        LOCALS = -$10
        Y = -$10
        X = -$E
        AREA = -$C
        IS_TOP = -2
        WINDOW = 8
    .endenum
    ; D7: the window. D6: its parts, <WindowPart>. D5: those for a border at the right, and D4: those for one at the
    ; bottom. D3: the width of the title. A5: the address of what is left for the next object, relative to the object
    ; that contains it.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::AREA,a6],a5
    cmp.w #-1,d7
    bne TestIfTop
    moveq #1,d0
    bra.w Return
    TestIfTop:
    cmp.w [TopWindow],d7
    beq IsTop
    clr.w d0
    bra StartBorders
    IsTop:
    moveq #1,d0
    StartBorders:
    move.w d0,[Frame::IS_TOP,a6]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],d6
    move.l #BorderObjects,[a7]
    move.w #BORDER_OBJECTS,-[a7]
    CallGem ClearTree
    addq.l #2,a7
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::NAME,a0],[TitleText]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::INFO,a0],[InfoText]
    move.l a5,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l #BorderObjects + ScreenObject::X,[a7]
    move.l a5,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [a5],[Frame::X,a6]
    move.w [2,a5],[Frame::Y,a6]
    clr.w d0
    move.w d0,[2,a5]
    move.w d0,[a5]

    ; The line with the title: the box to close the window at the left, that for the full size at the right, and the
    ; title between.
    move.w d6,d0
    and.w #TITLE_PARTS,d0
    beq.w TestInfo
    move.w [BoxHeight],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #WindowObject::TITLE_LINE,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [4,a5],d3
    btst #1,d6
    beq TestFullBox
    tst.w [Frame::IS_TOP,a6]
    beq TestFullBox
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #2,-[a7]
    move.w #1,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [BoxWidth],d0
    add.w d0,[a5]
    sub.w [BoxWidth],d3
    TestFullBox:
    btst #2,d6
    beq TestTitle
    tst.w [Frame::IS_TOP,a6]
    beq TestTitle
    sub.w [BoxWidth],d3
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w [2,a5],-[a7]
    move.w d3,-[a7]
    move.w [a5],d0
    add.w d0,[a7]
    move.w #4,-[a7]
    move.w #1,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    TestTitle:
    btst #0,d6
    beq UnderTitle
    move.w [BoxHeight],[a7]
    move.w d3,-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #3,-[a7]
    move.w #1,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7

    ; The title of the window on top has a pattern.
    tst.w [Frame::IS_TOP,a6]
    beq PlainTitle
    move.w #$11A1,[TitleText + EditedText::COLOR]
    bra UnderTitle
    PlainTitle:
    move.w #$1100,[TitleText + EditedText::COLOR]
    UnderTitle:
    clr.w [a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,[2,a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[6,a5]
    TestInfo:
    btst #4,d6
    beq PlaceInside
    move.w [BoxHeight],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #WindowObject::INFO,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,[2,a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[6,a5]
    PlaceInside:
    move.w [6,a5],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #WindowObject::INSIDE,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    addq.w #1,[a5]
    addq.w #1,[2,a5]
    subq.w #2,[4,a5]
    subq.w #2,[6,a5]
    move.w d6,d5
    and.w #WindowPart::SIZE_BOX | WindowPart::UP_ARROW | WindowPart::DOWN_ARROW | WindowPart::SLIDER_Y,d5
    move.w d6,d4
    and.w #WindowPart::SIZE_BOX | WindowPart::LEFT_ARROW | WindowPart::RIGHT_ARROW | WindowPart::SLIDER_X,d4
    tst.w d5
    beq TestBottom
    move.w [BoxWidth],d0
    subq.w #1,d0
    sub.w d0,[4,a5]
    TestBottom:
    tst.w d4
    beq PlaceWorkArea
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[6,a5]

    ; These two sums are thrown away.
    PlaceWorkArea:
    move.w [Frame::X,a6],d0
    add.w d0,[a5]
    move.w [Frame::Y,a6],d0
    add.w d0,[2,a5]
    moveq #1,d0
    move.w d0,[2,a5]
    move.w d0,[a5]
    move.w [6,a5],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #7,-[a7]
    move.w #6,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    tst.w d5
    beq TestIfAcross
    move.w [4,a5],d0
    add.w d0,[a5]
    move.w [6,a5],[a7]
    addq.w #2,[a7]
    move.w [4,a5],-[a7]
    addq.w #2,[a7]
    clr.w -[a7]
    move.w [a5],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_HEIGHT,a0],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_Y,a0],-[a7]
    move.w #WindowObject::BAR_Y,-[a7]
    move.w [Frame::IS_TOP,a6],-[a7]
    move.w d6,-[a7]
    CallGem BuildBar
    adda.l #16,a7
    TestIfAcross:
    tst.w d4
    beq TestSizeBox
    move.w [6,a5],d0
    add.w d0,[2,a5]
    move.w [6,a5],[a7]
    addq.w #2,[a7]
    move.w [4,a5],-[a7]
    addq.w #2,[a7]
    move.w [2,a5],-[a7]
    clr.w -[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_WIDTH,a0],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_X,a0],-[a7]
    move.w #WindowObject::BAR_X,-[a7]
    move.w [Frame::IS_TOP,a6],-[a7]
    move.w d6,-[a7]
    CallGem BuildBar
    adda.l #16,a7

    ; Where both bars meet is a box, which has its sign when it can change the size.
    TestSizeBox:
    tst.w d5
    beq Return
    tst.w d4
    beq Return
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    move.w #8,-[a7]
    move.w #6,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    tst.w [Frame::IS_TOP,a6]
    beq WithoutSign
    btst #5,d6
    beq WithoutSign
    move.l #$6011100,d0
    bra SetSizeBox
    WithoutSign:
    move.l #$11100,d0
    SetSizeBox:
    move.l d0,[BorderObjects + 8 * ScreenObject::SIZE + ScreenObject::DETAILS]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.else

;; Makes <BorderObjects> the borders of a window. The boxes to close it and for the full size, the sign in the size box
;; and the bars' contents are only there for the window on top. For window -1 it does nothing.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
.proc BuildBorders
    .enum Frame
        LOCALS = -$10
        Y = -$10
        X = -$E
        AREA = -$C
        IS_TOP = -2
        WINDOW = 8
    .endenum
    ; D7: the window. D6: its parts, <WindowPart>. D5: those for a border at the right, and D4: those for one at the
    ; bottom. D3: the width of the title. A5: the address of what is left for the next object, relative to the object
    ; that contains it.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::AREA,a6],a5
    cmp.w #-1,d7
    bne TestIfTop
    moveq #1,d0
    bra.w Return
    TestIfTop:
    cmp.w [TopWindow],d7
    beq IsTop
    clr.w d0
    bra StartBorders
    IsTop:
    moveq #1,d0
    StartBorders:
    move.w d0,[Frame::IS_TOP,a6]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],d6
    move.l #BorderObjects,[a7]
    move.w #BORDER_OBJECTS,-[a7]
    CallGem ClearTree
    addq.l #2,a7
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::NAME,a0],[TitleText]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::INFO,a0],[InfoText]
    move.l a5,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l #BorderObjects + ScreenObject::X,[a7]
    move.l a5,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [a5],[Frame::X,a6]
    move.w [Rectangle::Y,a5],[Frame::Y,a6]
    clr.w d0
    move.w d0,[Rectangle::Y,a5]
    move.w d0,[a5]

    ; The line with the title: the box to close the window at the left, that for the full size at the right, and the
    ; title between.
    move.w d6,d0
    and.w #TITLE_PARTS,d0
    beq.w TestInfo
    move.w [BoxHeight],[a7]
    move.l [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    move.w #WindowObject::TITLE_LINE,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [Rectangle::WIDTH,a5],d3
    btst #1,d6 ; <WindowPart::CLOSE_BOX>
    beq TestFullBox
    tst.w [Frame::IS_TOP,a6]
    beq TestFullBox
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.l [a5],-[a7]
    move.l #WindowObject::TITLE_LINE << 16 | WindowObject::CLOSE_BOX,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [BoxWidth],d0
    add.w d0,[a5]
    sub.w [BoxWidth],d3
    TestFullBox:
    btst #2,d6 ; <WindowPart::FULL_BOX>
    beq TestTitle
    tst.w [Frame::IS_TOP,a6]
    beq TestTitle
    sub.w [BoxWidth],d3
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w d3,-[a7]
    move.w [a5],d0
    add.w d0,[a7]
    move.l #WindowObject::TITLE_LINE << 16 | WindowObject::FULL_BOX,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    TestTitle:
    btst #0,d6 ; <WindowPart::TITLE>
    beq UnderTitle
    move.w [BoxHeight],[a7]
    move.w d3,-[a7]
    move.l [a5],-[a7]
    move.l #WindowObject::TITLE_LINE << 16 | WindowObject::TITLE,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7

    ; The title of the window on top has a pattern.
    tst.w [Frame::IS_TOP,a6]
    beq PlainTitle
    move.w #$11A1,[TitleText + EditedText::COLOR]
    bra UnderTitle
    PlainTitle:
    move.w #$1100,[TitleText + EditedText::COLOR]
    UnderTitle:
    clr.w [a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,[Rectangle::Y,a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[Rectangle::HEIGHT,a5]
    TestInfo:
    btst #4,d6 ; <WindowPart::INFO>
    beq PlaceInside
    move.w [BoxHeight],[a7]
    move.l [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    move.w #WindowObject::INFO,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,[Rectangle::Y,a5]
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[Rectangle::HEIGHT,a5]

    ; Under the lines is a box with the program's part and the two bars.
    PlaceInside:
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    move.w #WindowObject::INSIDE,-[a7]
    clr.w -[a7]
    CallGem PlaceBorder
    adda.l #12,a7
    addq.w #1,[a5]
    addq.w #1,[Rectangle::Y,a5]
    subq.w #2,[Rectangle::WIDTH,a5]
    subq.w #2,[Rectangle::HEIGHT,a5]
    move.w d6,d5
    and.w #WindowPart::SIZE_BOX | WindowPart::UP_ARROW | WindowPart::DOWN_ARROW | WindowPart::SLIDER_Y,d5
    move.w d6,d4
    and.w #WindowPart::SIZE_BOX | WindowPart::LEFT_ARROW | WindowPart::RIGHT_ARROW | WindowPart::SLIDER_X,d4
    tst.w d5
    beq TestBottom
    move.w [BoxWidth],d0
    subq.w #1,d0
    sub.w d0,[Rectangle::WIDTH,a5]
    TestBottom:
    tst.w d4
    beq PlaceWorkArea
    move.w [BoxHeight],d0
    subq.w #1,d0
    sub.w d0,[Rectangle::HEIGHT,a5]

    ; These two sums are thrown away.
    PlaceWorkArea:
    move.w [Frame::X,a6],d0
    add.w d0,[a5]
    move.w [Frame::Y,a6],d0
    add.w d0,[Rectangle::Y,a5]
    moveq #1,d0
    move.w d0,[Rectangle::Y,a5]
    move.w d0,[a5]
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    move.l #WindowObject::INSIDE << 16 | WindowObject::WORK_AREA,-[a7]
    CallGem PlaceBorder
    adda.l #12,a7
    tst.w d5
    beq TestIfAcross
    move.w [Rectangle::WIDTH,a5],d0
    add.w d0,[a5]
    move.w [Rectangle::HEIGHT,a5],[a7]
    addq.w #2,[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    addq.w #2,[a7]
    clr.w -[a7]
    move.w [a5],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_HEIGHT,a0],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_Y,a0],-[a7]
    move.w #WindowObject::BAR_Y,-[a7]
    move.w [Frame::IS_TOP,a6],-[a7]
    move.w d6,-[a7]
    CallGem BuildBar
    adda.l #16,a7
    TestIfAcross:
    tst.w d4
    beq TestSizeBox
    move.w [Rectangle::HEIGHT,a5],d0
    add.w d0,[Rectangle::Y,a5]
    move.w [Rectangle::HEIGHT,a5],[a7]
    addq.w #2,[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    addq.w #2,[a7]
    move.w [Rectangle::Y,a5],-[a7]
    clr.w -[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_WIDTH,a0],-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_X,a0],-[a7]
    move.w #WindowObject::BAR_X,-[a7]
    move.w [Frame::IS_TOP,a6],-[a7]
    move.w d6,-[a7]
    CallGem BuildBar
    adda.l #16,a7

    ; Where both bars meet is a box, which has its sign when it can change the size.
    TestSizeBox:
    tst.w d5
    beq Return
    tst.w d4
    beq Return
    move.w [BoxHeight],[a7]
    move.w [BoxWidth],-[a7]
    move.l [a5],-[a7]
    move.l #WindowObject::INSIDE << 16 | WindowObject::SIZE_BOX,-[a7]
    CallGem PlaceBorder
    adda.l #10,a7
    tst.w [Frame::IS_TOP,a6]
    beq WithoutSign
    btst #5,d6 ; <WindowPart::SIZE_BOX>
    beq WithoutSign
    move.l #$6011100,d0
    bra SetSizeBox
    WithoutSign:
    move.l #$11100,d0
    SetSizeBox:
    move.l d0,[BorderObjects + 8 * ScreenObject::SIZE + ScreenObject::DETAILS]
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.endif

;; Makes a <GemMessage> and sends it to a program.
;; In: a7 = the stack, with the return address, the address of the room for the message, and seven words: its kind,
;;   <GemMessageKind>, the program's number, the window, and four words
;; Uses: d0-d2, a0-a2
.proc SendMessage
    .enum Frame
        MESSAGE = 8
        KIND = $C
        PROCESS = $E
        WINDOW = $10
        WORDS = $12
    .endenum
    link a6,#-4
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::KIND,a6],[a0]
    movea.l [Frame::MESSAGE,a6],a0
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[GemMessage::SENDER,a0]
    movea.l [Frame::MESSAGE,a6],a0
    clr.w [GemMessage::MORE_BYTES,a0]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::WINDOW,a6],[GemMessage::WINDOW,a0]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::WORDS,a6],[GemMessage::WORDS,a0]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::WORDS + 2,a6],[$A,a0]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::WORDS + 4,a6],[$C,a0]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [Frame::WORDS + 6,a6],[$E,a0]
    move.l [Frame::MESSAGE,a6],[a7]
    move.w #16,-[a7]
    move.w [Frame::PROCESS,a6],-[a7]
    move.w #2,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Sends a window's program the message <GemMessageKind::REDRAW> for the part of a rectangle that is within the smallest
;; rectangle around all pieces of the window that can be seen. When they have nothing in common, or the rectangle has
;; nothing in common with the window's work area, it sends nothing.
;; In: a7 = the stack, with the return address, the window, a word, and the address of the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc SendRedraw
    .enum Frame
        LOCALS = -$10
        VISIBLE = -$10
        REDRAWN = -8
        WINDOW = 8
        AREA = $A
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::REDRAWN,a6],a5
    move.l a5,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.l a5,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq Return
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [GemMemory::WINDOWS + WindowRecord::VISIBLE,a0],-[a7]
    CallGem UnitePieces
    addq.l #4,a7
    tst.w d0
    beq Return
    move.l a5,[a7]
    move.l a6,-[a7]
    addi.l #Frame::VISIBLE,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq Return
    .if TOS_VERSION < $102
    move.w [6,a5],[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    .else
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    .endif
    move.w d7,-[a7]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    movea.l [GemMemory::WINDOWS + WindowRecord::PROCESS,a0],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #GemMessageKind::REDRAW,-[a7]
    move.l #RedrawMessage,-[a7]
    CallGem SendMessage
    .if TOS_VERSION < $102
    adda.l #16,a7
    .else
    adda.l #18,a7
    .endif
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Cuts a rectangle to the desktop, for <MoveOnScreen>. When its left border was one pixel outside, the first column of
;; the other one is left out as well.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and that of the other one
;; Out: d0 = 1 when it was outside at the left by one pixel, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc CutAtLeft
    .enum Frame
        AREA = 8
        OTHER = $C
    .endenum
    ; D7: the left.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l [Frame::OTHER,a6],a4
    move.w [a5],d7
    move.l a5,[a7]
    move.l #DesktopArea,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    cmp.w #-1,d7
    bne Inside
    addq.w #1,[a4]
    subq.w #1,[Rectangle::WIDTH,a4]
    moveq #1,d0
    bra Return
    Inside:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Moves the picture of the window on top to its new place, when all of it that is needed is on the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address for the highest window that has to be
;;   drawn, 0 for all, and the address for the <Rectangle> that has to be drawn
;; Out: d0 = 1 when it was moved, or 0 when it has to be drawn at its new place. While <StopsWindows> is set, D0 and the
;;   two answers aren't set.
;; Uses: d1-d2, a0-a2
.proc MoveOnScreen
    .enum Frame
        LOCALS = -$10
        NEW_AREA = -$10
        OLD_AREA = -8
        WINDOW = 8
        LAST_ANSWER = $A
        AREA_ANSWER = $E
    .endenum
    ; D7: the window. D6: 1 when the old place was outside at the left by one pixel, and D5: the same for the new one,
    ; after the first cut may have moved it. A5: the address for the highest window to draw.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    movea.l [Frame::LAST_ANSWER,a6],a5
    tst.w [StopsWindows]
    bne.w Return
    move.l a6,[a7]
    subq.l #-Frame::OLD_AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::BEFORE,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    addq.w #2,[Frame::OLD_AREA + Rectangle::WIDTH,a6]
    addq.w #2,[Frame::OLD_AREA + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    addi.l #Frame::NEW_AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WITH_SHADOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7

    ; A part that was outside of the screen at the right or at the bottom, and comes into it, isn't there to be moved.
    move.w [Frame::OLD_AREA + Rectangle::WIDTH,a6],d0
    add.w [Frame::OLD_AREA,a6],d0
    cmp.w [GemScreenWidth],d0
    ble TestBottom
    move.w [Frame::NEW_AREA,a6],d0
    cmp.w [Frame::OLD_AREA,a6],d0
    blt DrawAnew
    TestBottom:
    move.w [Frame::OLD_AREA + 2,a6],d0
    add.w [Frame::OLD_AREA + Rectangle::HEIGHT,a6],d0
    cmp.w [GemScreenHeight],d0
    ble MoveIt
    move.w [Frame::NEW_AREA + 2,a6],d0
    cmp.w [Frame::OLD_AREA + 2,a6],d0
    bge MoveIt
    DrawAnew:
    move.l a6,[a7]
    addi.l #Frame::NEW_AREA,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::OLD_AREA,[a7]
    CallGem UniteRectangles
    addq.l #4,a7
    clr.w [a5]
    bra CutBoth
    MoveIt:
    move.w d7,[a5]
    CutBoth:
    move.l a6,[a7]
    addi.l #Frame::NEW_AREA,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::OLD_AREA,[a7]
    CallGem CutAtLeft
    addq.l #4,a7
    move.w d0,d6
    move.l a6,[a7]
    subq.l #-Frame::OLD_AREA,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_AREA,[a7]
    CallGem CutAtLeft
    addq.l #4,a7
    move.w d0,d5
    cmp.w [a5],d7
    bne TakeBoth
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    .if TOS_VERSION < $102
    move.w [Frame::OLD_AREA + Rectangle::HEIGHT,a6],[a7]
    move.w [Frame::OLD_AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::NEW_AREA + 2,a6],-[a7]
    move.w [Frame::NEW_AREA,a6],-[a7]
    move.w [Frame::OLD_AREA + 2,a6],-[a7]
    move.w [Frame::OLD_AREA,a6],-[a7]
    .else
    move.l [Frame::OLD_AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::NEW_AREA,a6],-[a7]
    move.l [Frame::OLD_AREA,a6],-[a7]
    .endif
    move.w #3,-[a7]
    CallGem CopyOnScreen
    .if TOS_VERSION >= $102
    adda.l #14,a7
    .endif

    ; The column of the left border that was outside is drawn, or the one that is left behind belongs to what is drawn.
    .if TOS_VERSION < $102
    adda.l #12,a7
    .endif
    cmp.w d5,d6
    beq TakeOldArea
    tst.w d5
    beq TestLeft
    subq.w #1,[Frame::OLD_AREA,a6]
    TestLeft:
    tst.w d6
    beq TakeOldArea
    subq.w #1,[Frame::NEW_AREA,a6]
    move.w #1,[Frame::NEW_AREA + Rectangle::WIDTH,a6]
    move.l a6,[a7]
    addi.l #Frame::NEW_AREA,[a7]
    CallGem SetDrawingArea
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w [TopWindow],-[a7]
    CallGem DrawWindow
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    TakeOldArea:
    lea [Frame::OLD_AREA,a6],a4
    bra SetArea
    TakeBoth:
    lea [Frame::NEW_AREA,a6],a4
    SetArea:
    move.l [Frame::AREA_ANSWER,a6],[a7]
    move.l a4,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    cmp.w [a5],d7
    beq WasMoved
    clr.w d0
    bra Return
    WasMoved:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the borders of some windows in a rectangle, and tells their programs to draw the rest, from the highest one
;; down.
;; In: a7 = the stack, with the return address; the lowest window to draw, a word, or 0 for the lowest of all; the
;;   address of the <Rectangle>, which is cut to the desktop; and the highest window, or 0 for the highest of all, and 1
;;   to leave out the one on top, two words
;; Uses: d0-d2, a0-a2
.proc RedrawWindows
    .enum Frame
        FIRST = 8
        AREA = $A
        LAST = $E
        SKIPS_TOP = $10
    .endenum
    ; D7: the lowest window to draw. D6: the one that is drawn now, and D5: the one that the search for the next one has
    ; come to. D3: 1 when there is no other.
    link a6,#0
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::FIRST,a6],d7
    movea.l [Frame::AREA,a6],a5
    move.w [Frame::LAST,a6],d6
    tst.w [StopsWindows]
    bne.w Return
    move.l a5,[a7]
    move.l #DesktopArea,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    CallGem HideMouse, HideMouse2
    tst.w d7
    bne TestIfAny
    move.w [WindowObjects + ScreenObject::FIRST],d7
    TestIfAny:
    cmp.w #-1,d7
    beq Done
    tst.w d6
    bne NextWindow
    move.w [WindowObjects + ScreenObject::LAST],d6
    NextWindow:
    tst.w [Frame::SKIPS_TOP,a6]
    beq DrawIt
    cmp.w [TopWindow],d6
    beq FindBelow
    DrawIt:
    move.l a5,[a7]
    CallGem SetDrawingArea
    clr.w [a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    move.l a5,[a7]
    move.w d6,-[a7]
    CallGem SendRedraw
    addq.l #2,a7

    ; The next one down is found from the first one up.
    FindBelow:
    move.w d7,d5
    cmp.w d6,d5
    beq IsFirst
    clr.w d0
    bra SetIfDone
    IsFirst:
    moveq #1,d0
    SetIfDone:
    move.w d0,d3
    bra TestIfFound
    LookAtNext:
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    add.l #WindowObjects,d0
    movea.l d0,a0
    move.w [a0],d4
    cmp.w d6,d4
    bne GoUp
    move.w d5,d6
    bra TestIfFound
    GoUp:
    move.w d4,d5
    TestIfFound:
    cmp.w d6,d5
    bne LookAtNext
    tst.w d3
    beq NextWindow
    Done:
    CallGem ShowMouse
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Gives a window another place or size, or shows a change of the windows' order, and draws what that uncovers.
;; <WindowObjects> already has the new order.
;;
;; The caller's rectangle can be changed.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its new <Rectangle>
;; Uses: d0-d2, a0-a2
.proc ChangeWindow
    .enum Frame
        LOCALS = -$12
        LAST = -$E
        SKIPS_TOP = -$A
        REDRAWN = -8
        WINDOW = 8
        AREA = $A
    .endenum
    ; D7: the window. D5: the window that was on top. D6: the first window to draw, or 0 for the desktop and all
    ; windows. A4: the address of the rectangle to draw, at first the old place.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    movea.l [Frame::AREA,a6],a5
    lea [Frame::REDRAWN,a6],a4
    move.l a4,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a4,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::BEFORE,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l a5,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.w d7,[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem FindWindowPlace
    addq.l #2,a7
    movea.l d0,a3
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    .if TOS_VERSION < $102
    move.w [6,a5],-[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    .else
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    .endif
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],-[a7]
    move.w #1,-[a7]
    CallGem FindWindowSize
    adda.l #24,a7
    move.w #8,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l #FindPieces,-[a7]
    move.w #-1,-[a7]
    clr.w -[a7]
    move.l [WindowTree],-[a7]
    CallGem VisitObjects, VisitObjects2
    adda.l #16,a7
    move.w [TopWindow],d5
    move.w [WindowObjects + ScreenObject::LAST],[TopWindow]
    CallGem GiveTopWindowMouse
    tst.w [StopsWindows]
    beq FindChange
    moveq #1,d0
    bra.w Return
    FindChange:
    move.w d7,d6
    clr.w [Frame::LAST,a6]
    clr.w [Frame::SKIPS_TOP,a6]
    move.w [a5],d0
    cmp.w [a4],d0
    bne.w PlaceChanged
    move.w [Rectangle::Y,a5],d0
    cmp.w [Rectangle::Y,a4],d0
    bne.w PlaceChanged
    move.w [Rectangle::WIDTH,a5],d0
    cmp.w [Rectangle::WIDTH,a4],d0
    bne.w SizeChanged
    move.w [Rectangle::HEIGHT,a5],d0
    cmp.w [Rectangle::HEIGHT,a4],d0
    bne.w SizeChanged
    cmp.w [WindowObjects + ScreenObject::LAST],d7
    bne NothingToDraw
    cmp.w d5,d7
    bne TopChanged
    NothingToDraw:
    moveq #1,d0
    bra.w Return

    ; The window has only come to the top. When no window covered any of it before, and nothing covers any of the one
    ; that was on top, their borders are all that changes.
    TopChanged:
    cmp.w #-1,d5
    beq NoOldTop
    move.w #1,[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.w d5,-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    move.w d5,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    btst #1,[GemMemory::WINDOWS + WindowRecord::FLAGS + 1,a0]
    beq WasFree
    clr.w d0
    bra SetIfFree
    WasFree:
    moveq #1,d0
    SetIfFree:
    move.w d0,d4
    bra TestIfFree
    NoOldTop:
    moveq #1,d4
    TestIfFree:
    tst.w d4
    beq DrawArea
    tst.w [WasUncovered]
    beq DrawArea
    move.w #1,[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.w [TopWindow],-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    moveq #1,d0
    bra.w Return
    DrawArea:
    bra SizeDone

    ; The size has changed, but not the place. A window that hasn't become larger only needs its borders, and its
    ; program isn't told to draw. The code draws and leaves out the window on top for that, whichever window has
    ; changed. When it has become smaller in one direction, all below it is drawn.
    SizeChanged:
    move.w [Rectangle::WIDTH,a5],d0
    cmp.w [Rectangle::WIDTH,a4],d0
    bgt TestIfSmaller
    move.w [Rectangle::HEIGHT,a5],d0
    cmp.w [Rectangle::HEIGHT,a4],d0
    bgt TestIfSmaller
    move.w d7,[Frame::LAST,a6]
    move.w #1,[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.w [TopWindow],-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    move.w #1,[Frame::SKIPS_TOP,a6]
    TestIfSmaller:
    move.w [Rectangle::WIDTH,a5],d0
    cmp.w [Rectangle::WIDTH,a4],d0
    blt FromDesktop
    move.w [Rectangle::HEIGHT,a5],d0
    cmp.w [Rectangle::HEIGHT,a4],d0
    bge TakeLarger
    FromDesktop:
    clr.w d6
    TakeLarger:
    move.w [Rectangle::WIDTH,a4],[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    addq.w #2,d0
    move.w d0,[Rectangle::WIDTH,a4]
    move.w [Rectangle::HEIGHT,a4],[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    addq.w #2,d0
    move.w d0,[Rectangle::HEIGHT,a4]
    SizeDone:
    bra.w TestTop

    ; It has moved, or it is new. When its new place has all of the old one in it, only the new one is drawn.
    PlaceChanged:
    tst.w [Rectangle::WIDTH,a4]
    beq TakeNew
    tst.w [Rectangle::HEIGHT,a4]
    beq TakeNew
    move.w [a5],d0
    cmp.w [a4],d0
    bgt TestIfMoved
    move.w [Rectangle::Y,a5],d0
    cmp.w [Rectangle::Y,a4],d0
    bgt TestIfMoved
    move.w [a4],d0
    add.w [Rectangle::WIDTH,a4],d0
    move.w [a5],d1
    add.w [Rectangle::WIDTH,a5],d1
    cmp.w d1,d0
    bgt TestIfMoved
    move.w [Rectangle::Y,a4],d0
    add.w [Rectangle::HEIGHT,a4],d0
    move.w [Rectangle::Y,a5],d1
    add.w [Rectangle::HEIGHT,a5],d1
    cmp.w d1,d0
    bgt TestIfMoved
    TakeNew:
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    bra TestTop
    TestIfMoved:
    move.w [Rectangle::WIDTH,a5],d0
    cmp.w [Rectangle::WIDTH,a4],d0
    bne TestIfClosed
    move.w [Rectangle::HEIGHT,a5],d0
    cmp.w [Rectangle::HEIGHT,a4],d0
    bne TestIfClosed
    cmp.w [TopWindow],d7
    bne TestIfClosed
    move.l a4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::LAST,[a7]
    move.w d7,-[a7]
    CallGem MoveOnScreen
    addq.l #6,a7
    move.w d0,[Frame::SKIPS_TOP,a6]
    clr.w d6
    TestIfClosed:
    tst.w [Rectangle::WIDTH,a5]
    beq AllFromDesktop
    tst.w [Rectangle::HEIGHT,a5]
    bne TestIfUncovers

    ; A closed window has no size, so everything where it was is drawn.
    AllFromDesktop:
    clr.w d6
    TestIfUncovers:
    tst.w d6
    beq TestTop
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem UniteRectangles
    addq.l #4,a7
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem IsSameRectangle, IsSameRectangle2
    addq.l #4,a7
    tst.w d0
    bne TestTop
    clr.w d6

    ; When another window is on top now, its borders change, and so do those of the one before.
    TestTop:
    cmp.w [WindowObjects + ScreenObject::LAST],d5
    beq TestIfDesktop
    cmpi.w #-1,[TopWindow]
    beq TestIfDesktop
    move.l a5,[a7]
    move.w [TopWindow],-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem UniteRectangles
    addq.l #4,a7
    cmp.w #-1,d5
    beq TestIfDesktop
    cmp.w d7,d5
    beq TestIfDesktop
    move.w #1,[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.w d5,-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    TestIfDesktop:
    tst.w d6
    bne DrawThem
    move.l a4,[a7]
    CallGem DrawDesktop
    DrawThem:
    move.w [Frame::SKIPS_TOP,a6],[a7]
    move.w [Frame::LAST,a6],-[a7]
    move.l a4,-[a7]
    move.w d6,-[a7]
    CallGem RedrawWindows
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Tells the next piece of a window that can be seen, for `wind_get`.
;; In: a7 = the stack, with the return address, the window, a word, the address of the <VisiblePiece> to start from,
;;   that of a <Rectangle> to keep to, and the address for the <Rectangle>, whose width and height are 0 when there is
;;   no more
;; Uses: d0-d2, a0-a2
.proc GetNextPiece
    .enum Frame
        WINDOW = 8
        PIECE = $A
        AREA = $E
        ANSWER = $12
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PIECE,a6],a5
    movea.l [Frame::ANSWER,a6],a4
    bra TestIfMore
    TryPiece:
    move.l a4,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    movea.l [a5],a5
    move.w [Frame::WINDOW,a6],d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l a5,[GemMemory::WINDOWS + WindowRecord::NEXT_VISIBLE,a0]
    move.l a4,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne Return
    TestIfMore:
    move.l a5,d0
    bne TryPiece
    clr.w d0
    move.w d0,[Rectangle::HEIGHT,a4]
    move.w d0,[Rectangle::WIDTH,a4]
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Tells the smallest rectangle that has all pieces of a window in it.
;; In: a7 = the stack, with the return address, the address of the first <VisiblePiece> or 0, and the address for the
;;   <Rectangle>
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
.proc UnitePieces
    .enum Frame
        PIECE = 8
        ANSWER = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PIECE,a6],a5
    movea.l [Frame::ANSWER,a6],a4
    move.l a5,d0
    bne TakeFirst
    clr.w d0
    bra Return
    TakeFirst:
    move.l a4,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    movea.l [a5],a5
    bra TestIfMore
    AddPiece:
    move.l a4,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    CallGem UniteRectangles
    addq.l #4,a7
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne AddPiece
    moveq #1,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Starts without windows: puts all pieces into <FreePieces>, and prepares <WindowObjects>, <BorderObjects> and window
;; 0, the desktop.
;; Uses: d0-d2, a0-a2
.proc StartWindows
    ; D6: the title. D7: the index.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    CallGem FreeAllPieces
    move.l #WindowObjects,[a7]
    clr.w -[a7]
    move.w #ScreenObject::SIZE * GEM_WINDOWS,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l #WindowObjects,[a7]
    move.w #GEM_WINDOWS,-[a7]
    CallGem ClearTree
    addq.l #2,a7
    clr.w d7
    bra TestWindows
    NextWindow:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    clr.w [GemMemory::WINDOWS,a0]
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l #0,[GemMemory::WINDOWS + WindowRecord::VISIBLE,a0]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #WindowObjects,d0
    movea.l d0,a0
    move.w #ObjectKind::FRAME,[ScreenObject::KIND,a0]
    addq.w #1,d7
    TestWindows:
    cmp.w #GEM_WINDOWS,d7
    blt NextWindow

    ; The desktop has the colors of the line at the top.
    move.w #ObjectKind::BOX,[WindowObjects + ScreenObject::KIND]
    move.l [TitleTree],d6
    movea.l d6,a0
    adda.l #ScreenObject::DETAILS,a0
    move.l [a0],[WindowObjects + ScreenObject::DETAILS]
    move.l #BorderObjects,[a7]
    clr.w -[a7]
    move.w #ScreenObject::SIZE * BORDER_OBJECTS,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l #BorderObjects,[a7]
    move.w #BORDER_OBJECTS,-[a7]
    CallGem ClearTree
    addq.l #2,a7
    clr.w d7
    bra TestBorders
    NextBorder:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #BorderObjects,d0
    movea.l d0,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #BorderKinds,a1
    move.w [a1],[ScreenObject::KIND,a0]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l #BorderObjects,d0
    movea.l d0,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #BorderDetails,a1
    move.l [a1],[ScreenObject::DETAILS,a0]
    addq.w #1,d7
    TestBorders:
    cmp.w #BORDER_OBJECTS,d7
    blt NextBorder

    ; A window has a shadow.
    move.w #ObjectState::SHADOWED,[BorderObjects + ScreenObject::STATE]

    ; The desktop's only piece is the screen without the menu bar.
    CallGem TakePiece
    movea.l d0,a4
    move.l a4,[GemData + GemMemory::WINDOWS + WindowRecord::VISIBLE]
    clr.l [a4]
    clr.w [VisiblePiece::AREA,a4]
    move.w [BoxHeight],[VisiblePiece::AREA + Rectangle::Y,a4]
    move.w [GemScreenWidth],[VisiblePiece::AREA + Rectangle::WIDTH,a4]
    move.w [GemScreenHeight],d0
    sub.w [BoxHeight],d0
    move.w d0,[VisiblePiece::AREA + Rectangle::HEIGHT,a4]
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l [CurrentProcess],-[a7]
    CallGem StartWindowRecord
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.l #ScreenArea,[a7]
    clr.w -[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l #ScreenArea,[a7]
    clr.w -[a7]
    move.w #WindowPlace::BEFORE,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l #DesktopArea,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l #DesktopArea,[a7]
    clr.w -[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.w #-1,[TopWindow]
    move.l #WindowObjects,[WindowTree]
    move.l #BorderObjects,[BorderTree]
    clr.l [OwnDesktop]
    clr.w [StopsWindows]
    move.l #TitleText,[a7]
    move.l #BorderText,-[a7]
    move.w #EditedText::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.l #InfoText,[a7]
    move.l #BorderText,-[a7]
    move.w #EditedText::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.w #2,[TitleText + EditedText::ALIGN]
    move.l #TitleText,[BorderObjects + 3 * ScreenObject::SIZE + ScreenObject::DETAILS]
    move.l #InfoText,[BorderObjects + 5 * ScreenObject::SIZE + ScreenObject::DETAILS]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Takes a window, but doesn't show it: the AES's `wind_create`.
;; In: a7 = the stack, with the return address, its parts, <WindowPart>, a word, and the address of its largest
;;   <Rectangle>
;; Out: d0 = the window's number, or -1 when there are eight already, with the desktop
;; Uses: d1-d2, a0-a2
.proc CreateWindow
    .enum Frame
        PARTS = 8
        AREA = $A
    .endenum
    ; D7: the window.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIfFree
    NextWindow:
    addq.w #1,d7
    TestIfFree:
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    btst #0,[GemMemory::WINDOWS + WindowRecord::FLAGS + 1,a0]
    beq TestIfFound
    cmp.w #GEM_WINDOWS,d7
    blt NextWindow
    TestIfFound:
    cmp.w #GEM_WINDOWS,d7
    bge NoWindow
    move.w [Frame::PARTS,a6],[a7]
    move.w d7,-[a7]
    move.l [CurrentProcess],-[a7]
    CallGem StartWindowRecord
    addq.l #6,a7
    move.l #NoArea,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l #NoArea,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::BEFORE,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.l [Frame::AREA,a6],[a7]
    move.w d7,-[a7]
    clr.w -[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    move.w d7,d0
    bra Return
    NoWindow:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Puts a window on top, or takes it from the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address of its new <Rectangle>, and 1 to show it
;;   or 0 to take it away, a word
;; Uses: d0-d2, a0-a2
.proc ShowWindow
    .enum Frame
        LOCALS = -8
        NEW_AREA = -8
        WINDOW = 8
        AREA = $A
        OPENS = $E
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    movea.l [Frame::AREA,a6],a5
    move.l a6,[a7]
    subq.l #-Frame::NEW_AREA,[a7]
    move.l a5,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w #1,[a7]
    CallGem LockScreen
    tst.w [Frame::OPENS,a6]
    beq TakeAway
    move.w d7,[a7]
    clr.w -[a7]
    move.l #WindowObjects,-[a7]
    CallGem AppendObject
    addq.l #6,a7
    bra ChangeIt
    TakeAway:
    move.w d7,[a7]
    move.l [WindowTree],-[a7]
    CallGem RemoveObject
    addq.l #4,a7
    ChangeIt:
    move.l a6,[a7]
    subq.l #-Frame::NEW_AREA,[a7]
    move.w d7,-[a7]
    CallGem ChangeWindow
    addq.l #2,a7
    tst.w [Frame::OPENS,a6]
    beq Unlock
    move.l a5,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::BEFORE,-[a7]
    CallGem SetWindowPlace
    addq.l #4,a7
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows a window: the AES's `wind_open`.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its <Rectangle>
;; Uses: d0-d2, a0-a2
.proc OpenWindow
    .enum Frame
        WINDOW = 8
        AREA = $A
    .endenum
    link a6,#-4
    move.w #1,[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem ShowWindow
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Takes a window from the screen: the AES's `wind_close`.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
.proc CloseWindow
    .enum Frame
        WINDOW = 8
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l #NoArea,-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem ShowWindow
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Gives a window back: the AES's `wind_delete`. It only sets free its record, and doesn't close it.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
.proc DeleteWindow
    .enum Frame
        WINDOW = 8
    .endenum
    link a6,#-4
    move.w [Frame::WINDOW,a6],d0
    muls #WindowRecord::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    andi.w #$FFFE,[GemMemory::WINDOWS + WindowRecord::FLAGS,a0]
    ReturnGem 0
.endproc

;; Tells something about a window: the AES's `wind_get`.
;; In: a7 = the stack, with the return address, the window and the <WindowField>, two words, and the address for up to
;;   four words
;; Uses: d0-d2, a0-a2
.proc GetWindowField
    .enum Frame
        LOCALS = -8
        AREA = -8
        WINDOW = 8
        FIELD = $A
        ANSWER = $C
    .endenum
    ; D6: the <WindowPlace> to tell at the end, or -1.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    movea.l [Frame::ANSWER,a6],a5
    movea.l #GemData,a3
    moveq #-1,d6
    move.w [Frame::FIELD,a6],d0
    bra.w Choose
    WorkArea:
    moveq #WindowPlace::WORK,d6
    bra.w TestIfPlace
    WholeArea:
    moveq #WindowPlace::NOW,d6
    bra.w TestIfPlace
    AreaBefore:
    moveq #WindowPlace::BEFORE,d6
    bra.w TestIfPlace
    FullArea:
    clr.w d6
    bra.w TestIfPlace
    SliderX:
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_X,a0],[a5]
    bra.w TestIfPlace
    SliderY:
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_Y,a0],[a5]
    bra.w TestIfPlace
    SliderWidth:
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_WIDTH,a0],[a5]
    bra.w TestIfPlace
    SliderHeight:
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_HEIGHT,a0],[a5]
    bra.w TestIfPlace
    Top:
    cmpi.w #-1,[TopWindow]
    bne TakeTop
    clr.w d0
    bra SetTop
    TakeTop:
    move.w [TopWindow],d0
    SetTop:
    move.w d0,[a5]
    bra TestIfPlace
    Visible:
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    cmpi.w #WindowField::FIRST_VISIBLE,[Frame::FIELD,a6]
    bne NextVisible
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.l [GemMemory::WINDOWS + WindowRecord::VISIBLE,a0],d0
    bra GetPiece
    NextVisible:
    movea.l a3,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.l [GemMemory::WINDOWS + WindowRecord::NEXT_VISIBLE,a0],d0
    GetPiece:
    movea.l d0,a4
    move.l a5,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    move.l a4,-[a7]
    move.w d7,-[a7]
    CallGem GetNextPiece
    adda.l #10,a7
    bra TestIfPlace
    MenuMemory:
    move.l a5,[a7]
    addq.l #4,[a7]
    move.l a5,-[a7]
    CallGem GetMenuMemory
    addq.l #4,a7
    bra TestIfPlace
    .if TOS_VERSION >= $102
    bra TestIfPlace
    .endif
    Choose:
    subq.w #WindowField::WORK_AREA,d0
    cmp.w #WindowField::MENU_MEMORY - WindowField::WORK_AREA,d0
    bhi TestIfPlace
    asl.w #2,d0
    movea.w d0,a0
    adda.l #GetFieldRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfPlace:
    cmp.w #-1,d6
    beq Return
    move.l a5,[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Changes something of a window: the AES's `wind_set`.
;; In: a7 = the stack, with the return address, the window and the <WindowField>, two words, and the address of up to
;;   four words. Some fields change these.
;; Uses: d0-d2, a0-a2
.proc SetWindowField
    .enum Frame
        LOCALS = -$12
        AREA = -$12
        TRACK = -$A
        SMALLEST = -8
        LENGTH = -6
        OBJECT = -4
        WINDOW = 8
        FIELD = $A
        VALUES = $C
    .endenum
    ; D7: the window. D6: the <WindowField>. D5 and D4: a slider's place and its size.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::FIELD,a6],d6
    movea.l [Frame::VALUES,a6],a5
    movea.l #GemData,a4
    move.w #-1,[Frame::OBJECT,a6]
    move.w #1,[a7]
    CallGem LockScreen
    move.w d6,d0
    bra.w Choose
    Name:
    move.w #WindowObject::TITLE,[Frame::OBJECT,a6]
    bra.w TestIfText
    Info:
    move.w #WindowObject::INFO,[Frame::OBJECT,a6]
    bra.w TestIfText
    WholeArea:
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ChangeWindow
    addq.l #2,a7
    bra.w TestIfText
    Top:
    cmp.w [TopWindow],d7
    beq TopDone
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    btst #1,[GemMemory::WINDOWS + WindowRecord::FLAGS + 1,a0]
    beq IsFree
    clr.w d0
    bra SetIfFree
    IsFree:
    moveq #1,d0
    SetIfFree:
    move.w d0,[WasUncovered]
    move.w #-1,[a7]
    move.w d7,-[a7]
    move.l [WindowTree],-[a7]
    CallGem ReorderObject
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w d7,-[a7]
    CallGem ChangeWindow
    addq.l #2,a7
    TopDone:
    bra.w TestIfText
    Stop:
    tst.w d7
    beq Go
    move.w #1,[StopsWindows]
    bra StopDone
    Go:
    clr.w [StopsWindows]
    move.l a5,[a7]
    CallGem DrawDesktop
    clr.w [a7]
    clr.w -[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    CallGem RedrawWindows
    addq.l #8,a7
    StopDone:
    bra.w TestIfText
    Desktop:
    move.l [a5],[OwnDesktop]
    move.w [Rectangle::WIDTH,a5],[OwnDesktopObject]
    bra.w TestIfText

    ; The value is brought into the range from -1 to 1000.
    Slider:
    move.w [a5],[a7]
    move.w #-1,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[a5]
    move.w [a5],[a7]
    move.w #WHOLE_SLIDER,-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[a5]
    cmp.w #WindowField::SLIDER_WIDTH,d6
    beq Across
    cmp.w #WindowField::SLIDER_X,d6
    bne Down
    Across:
    cmp.w #WindowField::SLIDER_WIDTH,d6
    bne PlaceAcross
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [a5],d0
    move.w d0,[GemMemory::WINDOWS + WindowRecord::SLIDER_WIDTH,a0]
    move.w d0,d4
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_X,a0],d5
    bra PrepareAcross
    PlaceAcross:
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [a5],d0
    move.w d0,[GemMemory::WINDOWS + WindowRecord::SLIDER_X,a0]
    move.w d0,d5
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_WIDTH,a0],d4

    ; The track's length, the smallest size, and the place and the size in D5 and D4 aren't used.
    PrepareAcross:
    move.w [BorderObjects + 17 * ScreenObject::SIZE + ScreenObject::WIDTH],[Frame::LENGTH,a6]
    move.w #WindowObject::TRACK_X,[Frame::TRACK,a6]
    move.w [BoxWidth],[Frame::SMALLEST,a6]
    bra DrawTrack
    Down:
    cmp.w #WindowField::SLIDER_HEIGHT,d6
    bne PlaceDown
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [a5],d0
    move.w d0,[GemMemory::WINDOWS + WindowRecord::SLIDER_HEIGHT,a0]
    move.w d0,d4
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_Y,a0],d5
    bra PrepareDown
    PlaceDown:
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [a5],d0
    move.w d0,[GemMemory::WINDOWS + WindowRecord::SLIDER_Y,a0]
    move.w d0,d5
    movea.l a4,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::SLIDER_HEIGHT,a0],d4
    PrepareDown:
    move.w [BorderObjects + 12 * ScreenObject::SIZE + ScreenObject::HEIGHT],[Frame::LENGTH,a6]
    move.w #WindowObject::TRACK_Y,[Frame::TRACK,a6]
    move.w [BoxHeight],[Frame::SMALLEST,a6]
    DrawTrack:
    cmp.w [TopWindow],d7
    bne SliderDone
    move.w #1,[a7]
    move.w #8,-[a7]
    move.w [Frame::TRACK,a6],-[a7]
    move.w d7,-[a7]
    CallGem DrawWindow
    addq.l #6,a7
    SliderDone:
    bra TestIfText
    bra TestIfText
    Choose:
    subq.w #WindowField::NAME,d0
    cmp.w #WindowField::SLIDER_HEIGHT - WindowField::NAME,d0
    bhi TestIfText
    asl.w #2,d0
    movea.w d0,a0
    adda.l #SetFieldRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfText:
    cmpi.w #-1,[Frame::OBJECT,a6]
    beq Unlock
    .if TOS_VERSION < $102
    move.w [2,a5],[a7]
    move.w [a5],-[a7]
    .else
    move.l [a5],-[a7]
    .endif
    move.w [Frame::OBJECT,a6],-[a7]
    move.w d7,-[a7]
    CallGem SetWindowText
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the window that is at a place of the screen: the AES's `wind_find`.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Out: d0 = the window, or 0 for the desktop
;; Uses: d1-d2, a0-a2
.proc FindWindowAt
    .enum Frame
        PLACE = 8
    .endenum
    link a6,#-4
    .if TOS_VERSION < $102
    move.w [Frame::PLACE + 2,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    move.w #2,-[a7]
    clr.w -[a7]
    move.l [WindowTree],-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    ReturnGem 0
.endproc

;; Takes or gives back the right to draw on the screen, or the mouse: the AES's `wind_update`.
;; In: a7 = the stack, with the return address, and a word: 1 to take the screen, for which it waits, 0 to give it back,
;;   3 to take the mouse, or 2 to give that back
;; Uses: d0-d2, a0-a2
.proc LockScreen
    .enum Frame
        KIND = 8
    .endenum
    ; D7: the kind.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::KIND,a6],d7
    cmp.w #2,d7
    bge ForMouse
    tst.w d7
    beq GiveBack
    move.l #ScreenLock,[a7]
    CallGem TryLock
    tst.w d0
    bne WasTaken
    move.l [ScreenLockAddress],[a7]
    move.w #EventKind::LOCK,-[a7]
    CallGem AwaitOne
    addq.l #2,a7
    WasTaken:
    bra ScreenDone
    GiveBack:
    move.l #ScreenLock,[a7]
    CallGem GiveUpLock
    ScreenDone:
    bra Return
    ForMouse:
    subq.w #2,d7
    move.w d7,[a7]
    CallGem TakeMouse
    Return:
    ReturnGem SAVED_D7
.endproc

;; Tells the rectangle of a window whose program needs a certain part, or that part of a certain window: the AES's
;; `wind_calc`.
;; In: a7 = the stack, with the return address; 0 for the whole window or 1 for its program's part, the window's parts,
;;   <WindowPart>, and the four words of the other rectangle; and the addresses for the four words of the answer
;; Uses: d0-d2, a0-a2
.proc FindWindowSize
    .enum Frame
        KIND = 8
        PARTS = $A
        X = $C
        Y = $E
        WIDTH = $10
        HEIGHT = $12
        X_ANSWER = $14
        Y_ANSWER = $18
        WIDTH_ANSWER = $1C
        HEIGHT_ANSWER = $20
    .endenum
    ; D4, D6, D3 and D5: how thick the borders are at the left, at the top, at the right and at the bottom.
    link a6,#0
    movem.l d2-d7,-[a7]
    move.w [Frame::PARTS,a6],d7
    moveq #1,d4
    move.w d4,d3
    move.w d3,d5
    move.w d5,d6
    move.w d7,d0
    and.w #WindowPart::TITLE | WindowPart::CLOSE_BOX | WindowPart::FULL_BOX,d0
    beq TestInfo
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,d6
    TestInfo:
    btst #4,d7 ; <WindowPart::INFO>
    beq TestRight
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,d6
    TestRight:
    move.w d7,d0
    and.w #WindowPart::SIZE_BOX | WindowPart::UP_ARROW | WindowPart::DOWN_ARROW | WindowPart::SLIDER_Y,d0
    beq TestBottom
    move.w [BoxWidth],d0
    subq.w #1,d0
    add.w d0,d3
    TestBottom:
    move.w d7,d0
    and.w #WindowPart::SIZE_BOX | WindowPart::LEFT_ARROW | WindowPart::RIGHT_ARROW | WindowPart::SLIDER_X,d0
    beq TestKind
    move.w [BoxHeight],d0
    subq.w #1,d0
    add.w d0,d5
    TestKind:
    tst.w [Frame::KIND,a6]
    bne SetAnswers
    move.w d4,d0
    neg.w d0
    move.w d0,d4
    move.w d6,d0
    neg.w d0
    move.w d0,d6
    move.w d3,d0
    neg.w d0
    move.w d0,d3
    move.w d5,d0
    neg.w d0
    move.w d0,d5
    SetAnswers:
    move.w d4,d0
    add.w [Frame::X,a6],d0
    movea.l [Frame::X_ANSWER,a6],a1
    move.w d0,[a1]
    move.w d6,d0
    add.w [Frame::Y,a6],d0
    movea.l [Frame::Y_ANSWER,a6],a1
    move.w d0,[a1]
    move.w [Frame::WIDTH,a6],d0
    sub.w d4,d0
    sub.w d3,d0
    movea.l [Frame::WIDTH_ANSWER,a6],a1
    move.w d0,[a1]
    move.w [Frame::HEIGHT,a6],d0
    sub.w d6,d0
    sub.w d5,d0
    movea.l [Frame::HEIGHT_ANSWER,a6],a1
    move.w d0,[a1]
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc
