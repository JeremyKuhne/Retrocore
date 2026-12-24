; retrocore: style=strict
;; TOS: THE AES'S MOUSE
;;
;; How the mouse's buttons and its place get to the processes that wait for them. Tos.asm describes the system as a
;; whole.

;; Whether the mouse's buttons are as an event waits for.
;; In: a7 = the stack, with the return address, the buttons, a word, and four bytes: 0, or 1 to wait until the buttons
;;   aren't as told; the number of clicks; the buttons that count; and their state
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
.proc MatchButtons
    .enum Frame
        BUTTONS = 8
        WANTED = $A
    .endenum
    ; D7: the four bytes. D6: the first of them. D5: the buttons that count. D4: their state.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::WANTED,a6],d7
    move.l d7,d0
    moveq #$18,d1
    asr.l d1,d0
    and.l #$FF,d0
    move.w d0,d6
    move.l d7,d0
    asr.l #8,d0
    and.l #$FF,d0
    move.w d0,d5
    move.l d7,d0
    and.l #$FF,d0
    move.w d0,d4
    move.w d5,d0
    move.w d4,d1
    move.w [Frame::BUTTONS,a6],d2
    eor.w d2,d1
    and.w d1,d0
    beq AreThey
    clr.w d0
    bra TestReverse
    AreThey:
    moveq #1,d0
    TestReverse:
    cmp.w d0,d6
    bne AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells the events of a process that wait for the mouse's buttons what these are now, and finishes those that have
;; happened. Their answer is the number of the clicks, but not more than the event has asked for.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, the buttons, and the number of the clicks, words
;; Uses: d0-d2, a0-a2
.proc TellButtons
    .enum Frame
        PROCESS = 8
        BUTTONS = $C
        CLICKS = $E
    .endenum
    ; D6: the wanted clicks. D7: the clicks.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::CLICKS,a6],d7
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a5
    movea.l [ProcessInput::BUTTON_EVENTS,a5],a3
    bra TestIfMore
    TestEvent:
    movea.l [EventBlock::NEXT,a3],a4
    move.l [EventBlock::WAITS_FOR,a3],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    CallNearest MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TryNext
    move.l [EventBlock::WAITS_FOR,a3],d0
    moveq #$10,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    move.w d0,d6
    cmp.w #1,d6
    bls KeepAnswer
    subq.w #1,[ClickWaiters]
    KeepAnswer:
    clr.l d0
    move.w [Frame::BUTTONS,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.l d0,[EventBlock::ANSWER,a3]
    cmp.w d6,d7
    bls TakeWanted
    move.w d6,[a7]
    bra Answer
    TakeWanted:
    move.w d7,[a7]
    Answer:
    move.l a3,-[a7]
    CallNear AnswerEvent
    addq.l #4,a7
    TryNext:
    movea.l a4,a3
    TestIfMore:
    move.l a3,d0
    bne TestEvent
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes over the mouse's place. The VDI is asked for it, as the call may be late. Moving more than two pixels ends the
;; wait for another click.
;;
;; For <PlayEvents> the place is the one that the call has: the pointer is drawn there, and the VDI is told.
;;
;; When no button is pressed and the mouse has come to the menu's titles, the screen manager becomes its owner.
;; In: a7 = the stack, with the return address and the place, x and y, words
;; Uses: d0-d2, a0-a2
.proc HandleMouse
    .enum Frame
        LOCALS = -4
        NOW_Y = -4
        NOW_X = -2
        X = 8
        Y = $A
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    clr.l [a7]
    move.w #VDI_READ_MOUSE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w [VdiAnsweredPoints],[Frame::NOW_X,a6]
    move.w [VdiAnsweredPoints + 2],[Frame::NOW_Y,a6]
    tst.w [ClickTicks]
    beq KeepPlace
    move.w [GemMouseX],d0
    sub.w [Frame::NOW_X,a6],d0
    cmp.w #2,d0
    bgt EndClicks
    move.w [GemMouseX],d0
    sub.w [Frame::NOW_X,a6],d0
    cmp.w #-2,d0
    blt EndClicks
    move.w [GemMouseY],d0
    sub.w [Frame::NOW_Y,a6],d0
    cmp.w #2,d0
    bgt EndClicks
    move.w [GemMouseY],d0
    sub.w [Frame::NOW_Y,a6],d0
    cmp.w #-2,d0
    bge KeepPlace
    EndClicks:
    move.w [ClickTicks],[a7]
    CallGem CountClickTime
    KeepPlace:
    move.w [Frame::NOW_X,a6],[GemMouseX]
    move.w [Frame::NOW_Y,a6],[GemMouseY]
    tst.w [PlaysEvents]
    beq TestMenu

    ; The mouse, the VDI's device 1, is to answer at once.
    move.w #1,[VdiWords]
    move.w #2,[VdiWords + 2]
    move.l #2,[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem DrawPointerAt
    addq.l #2,a7
    move.w d7,[VdiPoints]
    move.w d6,[VdiPoints + 2]
    move.l #1 << 16,[a7]
    move.w #VDI_MOUSE_PLACE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w d7,[GemMouseX]
    move.w d6,[GemMouseY]
    TestMenu:
    tst.w [GemButtons]
    bne TellProcess
    tst.l [MenuTree]
    beq TellProcess
    move.l #MenuArea,[a7]
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    cmp.w [LeavesMenu],d0
    beq TellProcess
    move.l [ScreenManager],[MouseOwner]
    TellProcess:
    move.w [GemMouseY],[a7]
    move.w [GemMouseX],-[a7]
    move.l [MouseOwner],-[a7]
    CallNearest TellMousePlace
    addq.l #6,a7
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Tells the events of a process that wait for the mouse to enter or leave a rectangle where the mouse is, and finishes
;; those that have happened.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the place, x and y, words
;; Uses: d0-d2, a0-a2
.proc TellMousePlace
    .enum Frame
        PROCESS = 8
        X = $C
        Y = $E
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    movea.l [ProcessRecord::INPUT,a5],a0
    movea.l [ProcessInput::MOVE_EVENTS,a0],a4
    bra TestIfMore
    TestEvent:
    movea.l [EventBlock::NEXT,a4],a3
    move.l [Frame::X,a6],-[a7]
    move.l a4,-[a7]
    CallNearest MatchPlace
    addq.l #8,a7
    tst.w d0
    beq TryNext
    clr.w [a7]
    move.l a4,-[a7]
    CallNear AnswerEvent
    addq.l #4,a7
    TryNext:
    movea.l a3,a4
    TestIfMore:
    move.l a4,d0
    bne TestEvent
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Whether the mouse is where an event waits for it.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the mouse's place, x and y, words
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
.proc MatchPlace
    .enum Frame
        LOCALS = -$A
        INSIDE = -$A
        AREA = -8
        EVENT = 8
        X = $C
        Y = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    btst #3,[EventBlock::FLAGS + 1,a5]
    bne UntilLeft
    clr.w d0
    bra KeepInside
    UntilLeft:
    moveq #1,d0

    ; The rectangle is in the event in two longs.
    KeepInside:
    move.w d0,[Frame::INSIDE,a6]
    move.l [EventBlock::WAITS_FOR,a5],d0
    moveq #$10,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA,a6]
    move.l [EventBlock::WAITS_FOR,a5],d0
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l [EventBlock::ANSWER,a5],d0
    moveq #$10,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.l [EventBlock::ANSWER,a5],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    pea [Frame::AREA,a6]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #8,a7
    cmp.w [Frame::INSIDE,a6],d0
    bne AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc
