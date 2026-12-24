; retrocore: style=strict
;; TOS: VISITS TO THE OBJECTS OF A TREE
;;
;; What reads an object, and goes through all of a tree. Tos.AesObjects.asm has the rest.

.if TOS_VERSION < $102

;; Takes what is needed to draw an object out of its record: its size, its look, and its border, whose place depends on
;; the kind.
;;
;; When <ObjectFlag::INDIRECT_DETAILS> is set, the details lead to the real ones.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the details, a long,
;;   the <ObjectState>, the <ObjectKind>, the <ObjectFlag> word, the <Rectangle>, of which only the size is set, and the
;;   thickness of the border, a word
;; Out: d0 = the first byte of the details with its sign, the character of an object that has one
;; Uses: d1-d2, a0-a2
.proc TakeObjectDetails
    .enum Frame
        LOCALS = -$18
        RECORD = -$18
        TREE = 8
        OBJECT = $C
        DETAILS_ANSWER = $E
        STATE_ANSWER = $12
        KIND_ANSWER = $16
        FLAGS_ANSWER = $1A
        SIZE_ANSWER = $1E
        BORDER_ANSWER = $22
    .endenum
    ; D7: the thickness of the border. A3: the address for the size. A4: that for the flags. A5: that for the details.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::DETAILS_ANSWER,a6],a5
    movea.l [Frame::FLAGS_ANSWER,a6],a4
    movea.l [Frame::SIZE_ANSWER,a6],a3
    move.w #$C,[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::RECORD,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    move.w [Frame::RECORD + ScreenObject::WIDTH,a6],[4,a3]
    move.w [Frame::RECORD + ScreenObject::HEIGHT,a6],[6,a3]
    move.w [Frame::RECORD + ScreenObject::FLAGS,a6],[a4]
    move.l [Frame::RECORD + ScreenObject::DETAILS,a6],[a5]
    btst #0,[a4]
    beq TakeState
    movea.l [Frame::RECORD + ScreenObject::DETAILS,a6],a0
    move.l [a0],[a5]
    TakeState:
    movea.l [Frame::STATE_ANSWER,a6],a0
    move.w [Frame::RECORD + ScreenObject::STATE,a6],[a0]
    move.w [Frame::RECORD + ScreenObject::KIND,a6],d0
    and.w #$FF,d0
    movea.l [Frame::KIND_ANSWER,a6],a1
    move.w d0,[a1]
    clr.w d7
    movea.l [Frame::KIND_ANSWER,a6],a0
    move.w [a0],d0
    bra Choose
    Title:
    moveq #1,d7
    bra TestIfInside
    FromText:
    movea.l [a5],a0
    adda.l #EditedText::BORDER,a0
    move.w [a0],d7
    bra TestIfInside
    FromDetails:
    move.b [1,a5],d7
    ext.w d7
    bra TestIfInside

    ; A button has a border to the outside of 1 pixel, one more when it ends the dialog, and one more when Return
    ; chooses it.
    Button:
    subq.w #1,d7
    btst #2,[1,a4]
    beq TestDefault
    subq.w #1,d7
    TestDefault:
    btst #1,[1,a4]
    beq ButtonDone
    subq.w #1,d7
    ButtonDone:
    bra TestIfInside
    bra TestIfInside
    Choose:
    sub.w #ObjectKind::BOX,d0
    cmp.w #ObjectKind::TITLE - ObjectKind::BOX,d0
    bhi TestIfInside
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ObjectBorderRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfInside:
    cmp.w #$80,d7
    ble SetBorder
    sub.w #$100,d7
    SetBorder:
    movea.l [Frame::BORDER_ANSWER,a6],a0
    move.w d7,[a0]
    move.b [a5],d0
    ext.w d0
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Takes what is needed to draw an object out of its record: its size, its look, and its border, whose place depends on
;; the kind.
;;
;; When <ObjectFlag::INDIRECT_DETAILS> is set, the details lead to the real ones.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the details, a long,
;;   the <ObjectState>, the <ObjectKind>, the <ObjectFlag> word, the <Rectangle>, of which only the size is set, and the
;;   thickness of the border, a word
;; Out: d0 = the first byte of the details with its sign, the character of an object that has one
;; Uses: d1-d2, a0-a2
.proc TakeObjectDetails
    .enum Frame
        RECORD = -4
        TREE = 8
        OBJECT = $C
        DETAILS_ANSWER = $E
        STATE_ANSWER = $12
        KIND_ANSWER = $16
        FLAGS_ANSWER = $1A
        SIZE_ANSWER = $1E
        BORDER_ANSWER = $22
    .endenum
    .if TOS_VERSION < $104
    ; D7: the thickness of the border. A3: the address for the size. A4: that for the flags. A5: that for the details.
    link a6,#Frame::RECORD
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::DETAILS_ANSWER,a6],a5
    movea.l [Frame::FLAGS_ANSWER,a6],a4
    movea.l [Frame::SIZE_ANSWER,a6],a3
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,[Frame::RECORD,a6]
    movea.l [Frame::RECORD,a6],a0
    move.w [ScreenObject::WIDTH,a0],[Rectangle::WIDTH,a3]
    movea.l [Frame::RECORD,a6],a0
    move.w [ScreenObject::HEIGHT,a0],[Rectangle::HEIGHT,a3]
    movea.l [Frame::RECORD,a6],a0
    move.w [ScreenObject::FLAGS,a0],[a4]
    movea.l [Frame::RECORD,a6],a0
    move.l [ScreenObject::DETAILS,a0],[a5]
    movea.l [Frame::STATE_ANSWER,a6],a0
    movea.l [Frame::RECORD,a6],a1
    move.w [ScreenObject::STATE,a1],[a0]
    movea.l [Frame::RECORD,a6],a0
    move.w [ScreenObject::KIND,a0],d0
    and.w #$FF,d0
    movea.l [Frame::KIND_ANSWER,a6],a1
    move.w d0,[a1]
    btst #0,[a4]
    beq TestKind
    movea.l [Frame::RECORD,a6],a0
    movea.l [ScreenObject::DETAILS,a0],a0
    move.l [a0],[a5]
    .else
    ; D7: the thickness of the border. A3: the <ScreenObject>. A4: the address for the flags. A5: the address for the
    ; details.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::DETAILS_ANSWER,a6],a5
    movea.l [Frame::FLAGS_ANSWER,a6],a4
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    movea.l d0,a3
    adda.l [Frame::TREE,a6],a3
    movea.l [Frame::SIZE_ANSWER,a6],a0
    move.w [ScreenObject::WIDTH,a3],[Rectangle::WIDTH,a0]
    movea.l [Frame::SIZE_ANSWER,a6],a0
    move.w [ScreenObject::HEIGHT,a3],[Rectangle::HEIGHT,a0]
    move.w [ScreenObject::FLAGS,a3],[a4]
    move.l [ScreenObject::DETAILS,a3],[a5]
    movea.l [Frame::STATE_ANSWER,a6],a0
    move.w [ScreenObject::STATE,a3],[a0]
    move.w [ScreenObject::KIND,a3],d0
    and.w #$FF,d0
    movea.l [Frame::KIND_ANSWER,a6],a1
    move.w d0,[a1]
    btst #0,[a4]
    beq TestKind
    movea.l [ScreenObject::DETAILS,a3],a0
    move.l [a0],[a5]
    .endif
    TestKind:
    clr.w d7
    movea.l [Frame::KIND_ANSWER,a6],a0
    move.w [a0],d0
    bra Choose
    Title:
    moveq #1,d7
    bra TestIfInside
    FromText:
    movea.l [a5],a0
    adda.l #EditedText::BORDER,a0
    move.w [a0],d7
    bra TestIfInside
    FromDetails:
    move.b [1,a5],d7
    ext.w d7
    bra TestIfInside

    ; A button has a border to the outside of 1 pixel, one more when it ends the dialog, and one more when Return
    ; chooses it.
    Button:
    subq.w #1,d7
    btst #2,[1,a4] ; <ObjectFlag::ENDS_DIALOG>
    beq TestDefault
    subq.w #1,d7
    TestDefault:
    btst #1,[1,a4] ; <ObjectFlag::IS_DEFAULT>
    beq ButtonDone
    subq.w #1,d7
    ButtonDone:
    bra TestIfInside
    Choose:
    sub.w #ObjectKind::BOX,d0
    cmp.w #ObjectKind::TITLE - ObjectKind::BOX,d0
    bhi TestIfInside
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ObjectBorderRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfInside:
    cmp.w #128,d7
    ble SetBorder
    sub.w #256,d7
    SetBorder:
    movea.l [Frame::BORDER_ANSWER,a6],a0
    move.w d7,[a0]
    move.b [a5],d0
    ext.w d0
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.endif

;; Calls a routine for an object and those in it, down to a certain depth. Those in an object that is hidden,
;; <ObjectFlag::HIDDEN>, are left out, but it is itself visited.
;;
;; The routine gets the tree, the object, a word, and the object's place on the screen, two words, on the stack.
;; In: a7 = the stack, with the return address, the tree, the first object, and the object to stop at or -1, two words,
;;   the routine's address, the place of what contains the first object, two words, and how many levels to go below the
;;   first object, a word. There is room for the places of 6 levels, though the callers give up to 8.
;; Uses: d0-d2, a0-a2
.proc VisitObjects
    .enum Frame
        LOCALS = -$20
        Y_LEVELS = -$20
        X_LEVELS = -$10
        TREE = 8
        OBJECT = $C
        END = $E
        ROUTINE = $10
        X = $14
        Y = $16
        DEPTH = $18
    .endenum
    ; D7: the tree. D6: the object. D5: the one to stop at. D4: the next one. D3: its level, 1 for the first object. The
    ; two arrays have the places of all levels, first that of what contains the first object.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::END,a6],d5
    move.w [Frame::X,a6],[Frame::X_LEVELS,a6]
    move.w [Frame::Y,a6],[Frame::Y_LEVELS,a6]
    moveq #1,d3
    VisitObject:
    cmp.w d5,d6
    beq.w Return
    movea.w d3,a0
    subq.w #1,a0
    adda.l a0,a0
    move.w [-$10,a6,a0.l],d0
    movea.l d7,a1
    move.w d6,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    adda.l #ScreenObject::X,a1
    move.w [a1],d1
    add.w d1,d0
    movea.l a6,a1
    movea.w d3,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[-$10,a1]
    movea.w d3,a0
    subq.w #1,a0
    adda.l a0,a0
    move.w [-$20,a6,a0.l],d0
    movea.l d7,a1
    move.w d6,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    adda.l #ScreenObject::Y,a1
    move.w [a1],d1
    add.w d1,d0
    movea.l a6,a1
    movea.w d3,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[-$20,a1]
    movea.w d3,a0
    adda.l a0,a0
    move.w [-$20,a6,a0.l],-[a7]
    movea.w d3,a0
    adda.l a0,a0
    move.w [-$10,a6,a0.l],-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    movea.l [Frame::ROUTINE,a6],a0
    jsr [a0]
    DropFewArguments 10
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],d4
    cmp.w #-1,d4
    beq NextObject
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::FLAGS + 1,a0
    btst #7,[a0]
    bne NextObject
    cmp.w [Frame::DEPTH,a6],d3
    bgt NextObject
    addq.w #1,d3
    move.w d4,d6
    bra.w VisitObject
    NextObject:
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d4
    cmp.w d5,d4
    beq Return
    tst.w d6
    beq Return
    movea.l d7,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    cmp.w [a0],d6
    beq GoUp
    move.w d4,d6
    bra.w VisitObject
    GoUp:
    subq.w #1,d3
    move.w d4,d6
    bra NextObject
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Finds the object that contains another one: goes along those next to it, until the last one leads back.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for the number of
;;   its next one, a word, which is -1 for the root
;; Out: d0 = the object, or -1 for the root
;; Uses: d1-d2, a0-a2
.proc FindParent
    .enum Frame
        TREE = 8
        OBJECT = $C
        FOR_NEXT = $E
    .endenum
    ; D5: the next one. D6: the object. D7: the tree.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w d6,d5
    moveq #-1,d4
    tst.w d6
    bne NextObject
    moveq #-1,d5
    bra Return
    NextObject:
    move.w d5,d6
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d5
    cmp.w #$FFFF,d4
    bne TestIfLastChild
    move.w d5,d4
    TestIfLastChild:
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    cmp.w [a0],d6
    bne NextObject
    Return:
    movea.l [Frame::FOR_NEXT,a6],a0
    move.w d4,[a0]
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.else

;; Finds the object that contains another one: goes along those next to it, until the last one leads back.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = the object, or -1 for the root
;; Uses: d1-d2, a0-a2
.proc FindParent
    .enum Frame
        TREE = 8
        OBJECT = $C
    .endenum
    ; D5: the next one. D6: the object. D7: the tree.
    link a6,#0
    .if TOS_VERSION < $104
    movem.l d3-d7,-[a7]
    .else
    movem.l d4-d7,-[a7]
    .endif
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w d6,d5
    tst.w d6
    bne NextObject
    moveq #-1,d0
    bra Return
    NextObject:
    move.w d5,d6
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d5
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    cmp.w [a0],d6
    bne NextObject
    move.w d5,d0
    Return:
    .if TOS_VERSION < $104
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
    .else
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
    .endif
.endproc

.endif
