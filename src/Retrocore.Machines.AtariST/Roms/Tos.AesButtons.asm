; retrocore: style=strict
;; TOS: THE AES AND THE MOUSE'S BUTTON
;;
;; What the AES does when the mouse's buttons change. Tos.asm describes the system as a whole.

;; Takes over the state of the mouse's buttons, and chooses the process for a click with the left one: in <OwnedArea>
;; its owner, on the desktop the owner of window 0, and in the menu bar or on a window the screen manager. When the
;; screen manager is the mouse's owner already, it stays so. From TOS 2.06 on `FindMouseOwner` makes the choice.
;; In: a7 = the stack, with the return address, the buttons, and how often they were clicked, two words
;; Uses: d0-d2, a0-a2
.proc HandleButtons
    .enum Frame
        LOCALS = -2
        PLACE = -2
        BUTTONS = 8
        CLICKS = $A
    .endenum
    .if TOS_VERSION >= $206
    link a6,#-4
    move.l [MouseOwner],d0
    cmp.l [ScreenManager],d0
    beq KeepBefore
    move.w [Frame::BUTTONS,a6],[a7]
    bsr.w FindMouseOwner
    .else
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [MouseOwner],d0
    cmp.l [ScreenManager],d0
    beq.w KeepBefore
    cmpi.w #1,[Frame::BUTTONS,a6]
    bne.w KeepBefore
    tst.w [GemButtons]
    bne.w KeepBefore
    move.w [GemMouseX],d7
    move.w [GemMouseY],d6
    move.l #OwnedArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestMenuBar
    move.l [AreaOwner],[MouseOwner]
    bra KeepBefore
    TestMenuBar:
    move.l #MenuBarArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestWindows
    move.w #-1,[Frame::PLACE,a6]
    bra ChooseOwner
    TestWindows:
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    tst.w d0
    beq OnDesktop
    moveq #-1,d0
    bra KeepPlace
    OnDesktop:
    clr.w d0
    KeepPlace:
    move.w d0,[Frame::PLACE,a6]
    ChooseOwner:
    cmpi.w #-1,[Frame::PLACE,a6]
    bne TakeDesktopOwner
    move.l [ScreenManager],d0
    bra SetOwner
    TakeDesktopOwner:
    move.l [GemData + GemMemory::WINDOWS + WindowRecord::PROCESS],d0
    .endif
    SetOwner:
    move.l d0,[MouseOwner]
    KeepBefore:
    addq.w #1,[ButtonChanges]
    move.w [GemButtons],[ButtonsBefore]
    move.w [GemClicks],[ClicksBefore]
    move.w [GemMouseX],[MouseXBefore]
    move.w [GemMouseY],[MouseYBefore]
    move.w [Frame::BUTTONS,a6],[GemButtons]
    move.w [Frame::CLICKS,a6],[GemClicks]
    move.w [Frame::CLICKS,a6],[a7]
    move.w [GemButtons],-[a7]
    move.l [MouseOwner],-[a7]
    CallNearest TellButtons
    addq.l #6,a7
    .if TOS_VERSION >= $206
    ReturnGem 0
    .else
    ReturnGem SAVED_D6 | SAVED_D7
    .endif
.endproc
