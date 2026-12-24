; retrocore: style=strict
;; TOS: MENUS
;;
;; Menus. A menu's tree has the bar with the titles, <MenuTree>'s first part, and an object with the menus' boxes, of
;; which <OpenMenu> draws one. What is under it is kept in <MenuSave>.

;; Prepares a place for <WaitForEvents>: that of an object.
;; In: a7 = the stack, with the return address, the tree, the address for the word and the rectangle, the object, and 1
;;   to wait until the mouse leaves it or 0 until it enters it, two words
;; Uses: d0-d2, a0-a2
.proc SetMousePlace
    .enum Frame
        TREE = 8
        PLACE = $C
        OBJECT = $10
        LEAVES = $12
    .endenum
    link a6,#-4
    move.l [Frame::PLACE,a6],[a7]
    addq.l #2,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem GetObjectArea, GetObjectArea2
    addq.l #6,a7
    movea.l [Frame::PLACE,a6],a0
    move.w [Frame::LEAVES,a6],[a0]
    ReturnGem 0
.endproc

;; Sets or takes back bits of an object's state.
;; In: a7 = the stack, with the return address, the tree, the object, the bits, <ObjectState>, 1 to set them or 0 to
;;   take them back, 1 to draw the object or 0 not to, and 1 to leave a disabled object alone, five words
;; Out: d0 = 1, or 0 when the object is disabled and was left alone
;; Uses: d1-d2, a0-a2
.proc ChangeObjectState
    .enum Frame
        TREE = 8
        OBJECT = $C
        BITS = $E
        SETS = $10
        DRAWS = $12
        SKIPS_DISABLED = $14
    .endenum
    ; D5: the state. D6: the bits. D7: the tree.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::BITS,a6],d6
    movea.l d7,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w [a0],d5
    tst.w [Frame::SKIPS_DISABLED,a6]
    beq ChangeBits
    btst #3,d5 ; <ObjectState::DISABLED>
    beq ChangeBits
    clr.w d0
    bra Return
    ChangeBits:
    tst.w [Frame::SETS,a6]
    beq TakeBack
    or.w d6,d5
    bra DrawIt
    TakeBack:
    move.w d6,d0
    not.w d0
    and.w d0,d5
    DrawIt:
    tst.w [Frame::DRAWS,a6]
    beq SetState
    move.l #NoArea,[a7]
    CallGem SetDrawingArea
    SetState:
    move.w [Frame::DRAWS,a6],[a7]
    move.w d5,-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Selects a title or a line of a menu, or takes its selection back, unless the mouse is still on it.
;; In: a7 = the stack, with the return address, the tree, the object or -1 for none, the one that the mouse was on or is
;;   on now, and 1 to select it or 0 to take it back, three words
;; Out: d0 = 1 when the object was changed, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc ChangeSelected
    .enum Frame
        TREE = 8
        OBJECT = $C
        OTHER = $E
        SELECTS = $10
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::OBJECT,a6],d7
    cmp.w #-1,d7
    beq Skip
    cmp.w [Frame::OTHER,a6],d7
    beq Skip
    move.w #1,[a7]
    move.w #1,-[a7]
    move.w [Frame::SELECTS,a6],-[a7]
    move.w #1,-[a7]
    move.w d7,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear ChangeObjectState
    DropFewArguments 12
    bra Return
    Skip:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Keeps what is under a menu's box, or puts it back on the screen.
;; In: a7 = the stack, with the return address, 1 to keep it or 0 to put it back, a word, the tree, and the box, a word
;; Uses: d0-d2, a0-a2
.proc CopyUnderMenu
    .enum Frame
        LOCALS = -$C
        AREA = -8
        KEEPS = 8
        TREE = $A
        BOX = $E
    .endenum
    link a6,#Frame::LOCALS
    move.l #NoArea,[a7]
    CallGem SetDrawingArea
    .if TOS_VERSION < $104
    move.l a6,[a7]
    subq.l #8,[a7] ; <Frame::AREA>
    .else
    pea [Frame::AREA,a6]
    .endif
    move.w [Frame::BOX,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem GetObjectArea, GetObjectArea2
    .if TOS_VERSION < $104
    addq.l #6,a7
    .else
    adda.w #10,a7
    .endif

    ; The box's frame lies outside of it.
    subq.w #1,[Frame::AREA,a6]
    addq.w #2,[Frame::AREA + Rectangle::WIDTH,a6]
    addq.w #2,[Frame::AREA + Rectangle::HEIGHT,a6]
    tst.w [Frame::KEEPS,a6]
    beq PutBack
    move.l a6,[a7]
    subq.l #8,[a7] ; <Frame::AREA>
    CallGem SaveUnderDialog
    bra Return
    PutBack:
    move.l a6,[a7]
    subq.l #8,[a7] ; <Frame::AREA>
    CallGem RestoreUnderDialog
    Return:
    ReturnGem 0
.endproc

;; Shows a menu's title as selected and draws its box, when the title isn't disabled.
;; In: a7 = the stack, with the return address, the tree, and the title, a word
;; Out: d0 = the object that is the menu's box
;; Uses: d1-d2, a0-a2
.proc OpenMenu
    .enum Frame
        TREE = 8
        TITLE = $C
    .endenum
    ; D4: the count. D5: the box. D6: the title. D7: the tree.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::TITLE,a6],d6

    ; The boxes are in the last object under the root, in the order of the titles, of which the first is object 3.
    movea.l d7,a0
    movea.l #4,a1
    move.w [0,a1,d7.l],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],d5
    move.w d6,d4
    subq.w #2,d4
    bra TestIfFound
    NextBox:
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d5
    subq.w #1,d4
    TestIfFound:
    cmp.w #1,d4
    bgt NextBox
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    move.w #1,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear ChangeObjectState
    DropFewArguments 12
    tst.w d0
    beq Return
    move.w d5,[a7]
    move.l d7,-[a7]
    move.w #1,-[a7]
    CallNear CopyUnderMenu
    addq.l #6,a7
    move.w #8,[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    Return:
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Follows the mouse through the menus, from when it has come to the titles until the button chooses a line or ends it,
;; or until the mouse goes away while no menu is open.
;; In: a7 = the stack, with the return address and the addresses for the title and the line, two words
;; Out: d0 = 1 when a line that isn't disabled was chosen, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc TrackMenu
    .enum Frame
        LOCALS = -$36
        STATE = -$36
        ANSWERS = -$34
        OBJECT = -$28
        STAGE = -$26
        PLACE_2 = -$24
        PLACE_1 = -$1A
        HAPPENED = -$10
        OLD_TITLE = -$E
        RESULT = -$C
        TITLE = -$A
        IS_DONE = -8
        EVENTS = -6
        BUTTONS = -4
        TITLE_ANSWER = 8
        LINE_ANSWER = $C
    .endenum
    ; D7: the menu's tree. D6: the box of the menu that is open, or -1. D5: the line that the mouse is on, or -1. D4 and
    ; D3: what the two were before.
    .if TOS_VERSION < $102
    link a6,#-$34
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d2-d7,-[a7]
    move.l [MenuTree],d7

    ; The stages: 1 between the titles, 2 on a title, 3 on a line of the open menu, and 4 beside its lines. At first a
    ; press of the button ends it.
    move.w #1,[Frame::STAGE,a6]
    clr.w [Frame::IS_DONE,a6]
    move.l #1 << 16 | 1 << 8 | 1,[Frame::BUTTONS,a6]
    moveq #-1,d5
    move.w d5,d6
    move.w d6,[Frame::TITLE,a6]
    .if TOS_VERSION >= $102
    move.w #1,[a7]
    CallGem TakePointer
    .endif
    bra.w TestIfOver
    Await:
    move.w #GemEvent::BUTTON | GemEvent::PLACE_1,[Frame::EVENTS,a6]

    ; In each stage it waits for the button, and for the mouse to leave the object that it is on, except where 0 says
    ; that it is to enter one.
    move.w #1,[Frame::RESULT,a6]
    move.w [Frame::STAGE,a6],d0
    .if TOS_VERSION < $104
    bra.w ChooseStage
    .else
    BranchOver bra, ChooseStage
    .endif

    ; It waits for a title, or for the mouse to leave the bar.
    BetweenTitles:
    move.w #2,[Frame::OBJECT,a6]
    clr.w [Frame::RESULT,a6]
    ori.w #GemEvent::PLACE_2,[Frame::EVENTS,a6]
    move.w #1,[a7]
    move.w #1,-[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::PLACE_2,[a7]
    .else
    pea [Frame::PLACE_2,a6]
    .endif
    move.l d7,-[a7]
    CallNear SetMousePlace
    DropFewArguments 10
    bra AwaitThem
    OnTitle:
    move.w [Frame::TITLE,a6],[Frame::OBJECT,a6]
    bra AwaitThem

    ; It waits for the titles, or for the open menu.
    BesideLines:
    move.w #2,[Frame::OBJECT,a6]
    clr.w [Frame::RESULT,a6]
    ori.w #GemEvent::PLACE_2,[Frame::EVENTS,a6]
    clr.w [a7]
    move.w d6,-[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::PLACE_2,[a7]
    .else
    pea [Frame::PLACE_2,a6]
    .endif
    move.l d7,-[a7]
    CallNear SetMousePlace
    DropFewArguments 10
    bra AwaitThem
    OnLine:
    move.w d5,[Frame::OBJECT,a6]

    ; On a line it waits for the button to change: it can be pressed, or it is still held from before and is let go.
    CallGem GetMouseButtons
    and.w #1,d0
    beq AwaitPress
    move.l #1 << 16 | 1 << 8,d0
    bra SetButtons
    AwaitPress:
    move.l #1 << 16 | 1 << 8 | 1,d0
    SetButtons:
    move.l d0,[Frame::BUTTONS,a6]
    bra AwaitThem
    ChooseStage:
    cmp.w #1,d0
    .if TOS_VERSION < $104
    beq.w BetweenTitles
    .else
    beq BetweenTitles
    .endif
    cmp.w #2,d0
    beq OnTitle
    cmp.w #3,d0
    beq OnLine
    cmp.w #4,d0
    beq BesideLines
    AwaitThem:
    move.w [Frame::RESULT,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::PLACE_1,[a7]
    .else
    pea [Frame::PLACE_1,a6]
    .endif
    move.l d7,-[a7]
    CallNear SetMousePlace
    DropFewArguments 10
    .if TOS_VERSION < $104
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    .else
    pea [Frame::ANSWERS,a6]
    .endif
    clr.l -[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    clr.l -[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::PLACE_2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE_1,[a7]
    .else
    pea [Frame::PLACE_2,a6]
    pea [Frame::PLACE_1,a6]
    .endif
    move.w [Frame::EVENTS,a6],-[a7]
    CallGem WaitForEvents
    .if TOS_VERSION < $104
    DropFewArguments 22
    .else
    DropFewArguments 26
    .endif
    move.w d0,[Frame::HAPPENED,a6]
    btst #1,[Frame::HAPPENED + 1,a6] ; <GemEvent::BUTTON>
    beq TestIfDone

    ; The button ends it, except on a title: there it is only awaited the other way round.
    cmpi.w #2,[Frame::STAGE,a6]
    beq OnTitlePressed
    move.w #1,[Frame::IS_DONE,a6]
    bra TestIfDone
    OnTitlePressed:
    eori.l #1,[Frame::BUTTONS,a6]
    TestIfDone:
    tst.w [Frame::IS_DONE,a6]
    bne.w TestIfOver
    move.w [Frame::TITLE,a6],[Frame::OLD_TITLE,a6]
    move.w d5,d3
    move.w d6,d4

    ; First the mouse may be on a title. From TOS 1.02 on a disabled one doesn't count. For none, the state is read from
    ; in front of the tree.
    .if TOS_VERSION < $102
    move.w [Frame::ANSWERS + 2,a6],[a7]
    move.w [Frame::ANSWERS,a6],-[a7]
    move.w #1,-[a7]
    move.w #2,-[a7]
    .else
    move.l [Frame::ANSWERS,a6],-[a7]
    move.l #2 << 16 | 1,-[a7]
    .endif
    move.l d7,-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    DropFewArguments 10
    .else
    DropFewArguments 12
    .endif
    move.w d0,[Frame::TITLE,a6]
    .if TOS_VERSION >= $102
    movea.l d7,a0
    move.w [Frame::TITLE,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w [a0],[Frame::STATE,a6]
    .endif
    cmpi.w #-1,[Frame::TITLE,a6]
    .if TOS_VERSION >= $102
    beq NoTitle
    cmpi.w #ObjectState::DISABLED,[Frame::STATE,a6]
    .endif
    beq NoTitle

    ; Then it is on no line.
    moveq #-1,d5
    move.w #2,[Frame::STAGE,a6]
    bra ShowChanges
    NoTitle:
    move.w [Frame::OLD_TITLE,a6],[Frame::TITLE,a6]
    cmp.w #-1,d4
    beq NoMenu

    ; Or it is in the open menu.
    .if TOS_VERSION < $102
    move.w [Frame::ANSWERS + 2,a6],[a7]
    move.w [Frame::ANSWERS,a6],-[a7]
    .else
    move.l [Frame::ANSWERS,a6],-[a7]
    .endif
    move.w #1,-[a7]
    move.w d4,-[a7]
    move.l d7,-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    DropFewArguments 10
    .else
    DropFewArguments 12
    .endif
    move.w d0,d5
    cmp.w #-1,d5
    beq NoLine
    moveq #3,d0
    bra SetStage
    NoLine:
    moveq #4,d0
    SetStage:
    move.w d0,[Frame::STAGE,a6]
    bra ShowChanges

    ; No menu is open, and the mouse isn't on a title, so it is done. From TOS 1.02 on it isn't done while the title
    ; under the mouse is disabled.
    NoMenu:
    move.w #1,[Frame::STAGE,a6]
    .if TOS_VERSION >= $102
    cmpi.w #ObjectState::DISABLED,[Frame::STATE,a6]
    beq ShowChanges
    .endif
    move.w #1,[Frame::IS_DONE,a6]

    ; What the mouse has left loses its selection, and the old menu goes. What it is on now is selected, and a new menu
    ; is shown.
    ShowChanges:
    clr.w [a7]
    move.w d5,-[a7]
    move.w d3,-[a7]
    move.l d7,-[a7]
    CallNear ChangeSelected
    addq.l #8,a7
    clr.w [a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.w [Frame::OLD_TITLE,a6],-[a7]
    move.l d7,-[a7]
    CallNear ChangeSelected
    addq.l #8,a7
    tst.w d0
    beq SelectTitle
    move.w d4,[a7]
    move.l d7,-[a7]
    clr.w -[a7]
    CallNear CopyUnderMenu
    addq.l #6,a7
    SelectTitle:
    move.w #1,[a7]
    move.w [Frame::OLD_TITLE,a6],-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.l d7,-[a7]
    CallNear ChangeSelected
    addq.l #8,a7
    tst.w d0
    beq SelectLine
    move.w [Frame::TITLE,a6],[a7]
    move.l d7,-[a7]
    CallNear OpenMenu
    addq.l #4,a7
    move.w d0,d6
    SelectLine:
    move.w #1,[a7]
    move.w d3,-[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallNear ChangeSelected
    addq.l #8,a7
    TestIfOver:
    tst.w [Frame::IS_DONE,a6]
    beq.w Await
    clr.w [Frame::RESULT,a6]
    cmpi.w #-1,[Frame::TITLE,a6]
    beq Return
    move.w d6,[a7]
    move.l d7,-[a7]
    clr.w -[a7]
    CallNear CopyUnderMenu
    addq.l #6,a7
    cmp.w #-1,d5
    beq DeselectTitle

    ; A disabled line isn't an answer. The title of a chosen line stays selected.
    move.w #1,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #1,-[a7]
    move.w d5,-[a7]
    move.l d7,-[a7]
    CallNear ChangeObjectState
    DropFewArguments 12
    tst.w d0
    beq DeselectTitle
    movea.l [Frame::TITLE_ANSWER,a6],a0
    move.w [Frame::TITLE,a6],[a0]
    movea.l [Frame::LINE_ANSWER,a6],a0
    move.w d5,[a0]
    move.w #1,[Frame::RESULT,a6]
    bra Return
    DeselectTitle:
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.l d7,-[a7]
    CallNear ChangeObjectState
    DropFewArguments 12
    Return:
    .if TOS_VERSION >= $102
    clr.w [a7]
    CallGem TakePointer
    .endif
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Shows a menu's bar, or takes it away: the AES's `menu_bar`.
;;
;; In the first menu it puts the lines for the accessories, behind the first line and the line across. Up to TOS 1.62 it
;; also makes up an event of the button for the screen manager, so that it looks at the new menu. From TOS 2.05 on
;; `ReplaceAwaitedArea` changes the area that the manager waits for, and the call for the button, without one pressed,
;; ends no wait of its.
;; In: a7 = the stack, with the return address, the tree, and not 0 to show it, a word
;; Uses: d0-d2, a0-a2
.proc ShowMenuBar
    .enum Frame
        TREE = 8
        SHOWS = $C
    .endenum
    ; D7: the tree. D6: the number of a line from 1 on, and D5 its object. D4: the height of the lines so far. D3: the
    ; number of lines.
    link a6,#-4
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    tst.w [Frame::SHOWS,a6]
    beq.w TakeAway
    move.l d7,[MenuTree]
    move.l #MenuTitlesArea,[a7]
    move.w #2,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea, GetObjectArea2
    addq.l #6,a7
    .if TOS_VERSION >= $200
    move.l #MenuTitlesArea,[a7]
    move.l #MenuArea,-[a7]
    bsr.w ReplaceAwaitedArea
    addq.l #4,a7
    .endif
    move.l #MenuArea,[a7]
    move.l #MenuTitlesArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; This is the process's number.
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],d0
    ext.l d0
    move.l d0,[MenuProcess]
    movea.l d7,a0
    movea.l #4,a1
    move.w [0,a1,d7.l],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w [a0],[MenusObject]

    ; The first menu's box gets its lines anew: only the first without accessories.
    movea.l d7,a0
    move.w [MenusObject],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FIRST,a0
    move.w #-1,[a0]
    movea.l d7,a0
    move.w [MenusObject],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::LAST,a0
    move.w #-1,[a0]
    clr.w d4
    moveq #1,d6
    tst.w [AccessoryNameCount]
    beq WithoutAccessories
    move.w [AccessoryNameCount],d3
    addq.w #2,d3
    move.w [MenusObject],d0
    addq.w #3,d0
    move.w d0,[FirstAccessoryLine]
    bra AddLines
    WithoutAccessories:
    moveq #1,d3
    AddLines:
    bra TestIfDone
    AddLine:
    move.w d6,d5
    add.w [MenusObject],d5
    move.w d5,[a7]
    move.w [MenusObject],-[a7]
    move.l d7,-[a7]
    CallGem AddObject
    addq.l #6,a7

    ; The first two lines keep their texts.
    cmp.w #2,d6
    ble NextLine
    movea.l d7,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::DETAILS,a0
    movea.w d6,a1
    subq.w #3,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #AccessoryNames,a1
    move.l [a1],[a0]
    NextLine:
    add.w [LetterHeight],d4
    addq.w #1,d6
    TestIfDone:
    cmp.w d3,d6
    ble AddLine
    movea.l d7,a0
    move.w [MenusObject],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::HEIGHT,a0
    move.w d4,[a0]
    move.l #NoArea,[a7]
    CallGem SetDrawingArea
    move.w #8,[a7]
    move.w #1,-[a7]
    move.l d7,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    .if TOS_VERSION >= $104
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    .endif

    ; A line across the screen ends the bar.
    move.w [BoxHeight],[a7]
    subq.w #1,[a7]
    move.w [GemScreenWidth],-[a7]
    subq.w #1,[a7]
    move.w [BoxHeight],-[a7]
    subq.w #1,[a7]
    clr.w -[a7]
    CallGem DrawStraightLine, DrawStraightLine2
    addq.l #6,a7
    bra WakeManager
    TakeAway:
    clr.l [MenuTree]
    .if TOS_VERSION >= $200
    move.l #MenuBarArea,[a7]
    move.l #MenuArea,-[a7]
    bsr.w ReplaceAwaitedArea
    addq.l #4,a7
    .endif
    move.l #MenuArea,[a7]
    move.l #MenuBarArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    WakeManager:
    .if TOS_VERSION >= $200
    move.w #1,[a7]
    clr.w -[a7]
    .else
    addq.w #1,[SkippedClicks]
    move.w #1,[a7]
    move.w #1,-[a7]
    .endif
    move.l [ScreenManager],-[a7]
    CallGem TellButtons
    addq.l #6,a7
    .if TOS_VERSION >= $104
    CallGem GiveWay
    .endif
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells the accessories to close, as the program ends.
;; Uses: d0-d2, a0-a2
.proc CloseAccessories
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIfDone
    NextAccessory:
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    clr.l -[a7]
    .endif
    .else
    clr.l [a7]
    .endif
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w d7,-[a7]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #AccessoryOwners,a1
    move.w [0,a0,a1.l],-[a7]
    move.w #GemMessageKind::CLOSE_ACCESSORY,-[a7]
    move.l #ManagerMessage,-[a7]
    CallGem SendMessage
    .if TOS_VERSION < $102
    DropFewArguments 16
    .elseif TOS_VERSION < $104
    DropFewArguments 18
    .else
    DropFewArguments 14
    .endif
    addq.w #1,d7
    TestIfDone:
    cmp.w [AccessoryNameCount],d7
    blt NextAccessory
    ReturnGem SAVED_D7
.endproc

;; Gives an accessory a line in the first menu, or a process its name: the AES's `menu_register`.
;; In: a7 = the stack, with the return address, the accessory's process, or -1 to name the process that runs, a word,
;;   and the address of the text
;; Out: d0 = the accessory's number, or -1 when six have one already, a word. For a name it is 1.
;; Uses: d1-d2, a0-a2
.proc RegisterAccessory
    .enum Frame
        LOCALS = -$E
        NAME = -$E
        PROCESS = 8
        TEXT = $A
    .endenum
    ; D6: the text. D7: the process.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::PROCESS,a6],d7
    move.l [Frame::TEXT,a6],d6
    cmp.w #-1,d7
    bne AddLine

    ; The text isn't copied for a menu, but it is for the process's name.
    move.l d6,[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    .else
    pea [Frame::NAME,a6]
    .endif
    CallGem CopyText
    addq.l #4,a7
    .if TOS_VERSION < $104
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    .else
    pea [Frame::NAME,a6]
    .endif
    move.l [CurrentProcess],-[a7]
    CallGem SetProcessName
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
    moveq #1,d0
    bra Return
    bra Return
    AddLine:
    cmpi.w #6,[AccessoryNameCount]
    bge NoRoom
    movea.w [AccessoryNameCount],a0
    adda.l a0,a0
    adda.l #AccessoryOwners,a0
    move.w d7,[a0]
    movea.w [AccessoryNameCount],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryNames,a0
    move.l d6,[a0]
    addq.w #1,[AccessoryNameCount]
    move.w [AccessoryNameCount],d0
    subq.w #1,d0
    bra Return
    bra Return
    NoRoom:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION >= $200
;; Where the screen manager waits for the mouse to enter or leave a rectangle, has it wait for another one instead.
;; In: a7 = the stack, with the return address, the address of the old <Rectangle> and that of the new one
;; Uses: d0-d1, a0-a1
.proc ReplaceAwaitedArea
    .enum Frame
        LOCALS = -$C
        SIZE = -$C
        PLACE = -8
        MANAGER = -4
        OLD = 8
        NEW = $C
    .endenum
    ; A5: the <EventBlock>. Its place and its size are longs with two numbers each.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.l [ScreenManager],[Frame::MANAGER,a6]
    movea.l [Frame::MANAGER,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a0
    movea.l [ProcessInput::MOVE_EVENTS,a0],a5
    bra.w TestIfMore
    TestEvent:
    lea [EventBlock::WAITS_FOR,a5],a0
    move.l a0,[Frame::PLACE,a6]
    lea [EventBlock::ANSWER,a5],a0
    move.l a0,[Frame::SIZE,a6]
    movea.l [Frame::OLD,a6],a0
    move.w [a0],d0
    movea.l [Frame::PLACE,a6],a1
    move.w [a1],d1
    cmp.w d1,d0
    bne.w TryNext
    movea.l [Frame::OLD,a6],a0
    move.w [Rectangle::Y,a0],d0
    movea.l [Frame::PLACE,a6],a1
    move.w [2,a1],d1
    cmp.w d1,d0
    bne TryNext
    movea.l [Frame::OLD,a6],a0
    move.w [Rectangle::WIDTH,a0],d0
    movea.l [Frame::SIZE,a6],a1
    move.w [a1],d1
    cmp.w d1,d0
    bne TryNext
    movea.l [Frame::OLD,a6],a0
    move.w [Rectangle::HEIGHT,a0],d0
    movea.l [Frame::SIZE,a6],a1
    move.w [2,a1],d1
    cmp.w d1,d0
    bne TryNext
    movea.l [Frame::NEW,a6],a0
    move.w [a0],d0
    swap d0
    clr.w d0
    swap d0
    moveq #16,d1
    asl.l d1,d0
    movea.l [Frame::NEW,a6],a1
    move.w [Rectangle::Y,a1],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::WAITS_FOR,a5]
    movea.l [Frame::NEW,a6],a0
    move.w [Rectangle::WIDTH,a0],d0
    swap d0
    clr.w d0
    swap d0
    moveq #16,d1
    asl.l d1,d0
    movea.l [Frame::NEW,a6],a1
    move.w [Rectangle::HEIGHT,a1],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::ANSWER,a5]
    TryNext:
    movea.l [EventBlock::NEXT,a5],a5
    TestIfMore:
    move.l a5,d0
    bne.w TestEvent
    ReturnGem SAVED_A5
.endproc
.endif
