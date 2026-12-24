; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE MOUSE POINTER'S SHAPES, AND THE MOUSE'S OWNER
;;
;; What TOS 2.06 has of its own for the mouse: `graf_mouse` can keep a shape and take it back. <SetStartDrive> is in TOS
;; 2.05 too. Tos.asm describes the system as a whole.

;; Makes the drive C the current one, or without it the drive A.
.proc SetStartDrive
    link a6,#-4
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    asr.w #1,d0
    move.w d0,[a7]
    CallGem CallDsetdrv
    ReturnGem 0
.endproc

.if TOS_VERSION >= $206
;; Gives the mouse pointer a shape, which neither <MouseShapeNow> nor <MouseShapeBefore> gets to know.
;; In: a7 = the stack, with the return address and the shape's address
;; Uses: d0-d2, a0-a2
.proc PutMouseShape
    .enum Frame
        SHAPE = 8
    .endenum
    link a6,#-4
    CallGem HideMouse
    move.w #MOUSE_SHAPE_WORDS,[a7]
    move.l [Frame::SHAPE,a6],-[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    move.w #MOUSE_SHAPE_WORDS,[a7]
    clr.w -[a7]
    move.w #VDI_POINTER_SHAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    CallGem ShowMouse
    ReturnGem 0
.endproc

;; Gives the mouse pointer a shape, and keeps it and the one from before.
;; In: a7 = the stack, with the return address and the shape's address
;; Uses: d0-d2, a0-a2
.proc SetMouseShape
    .enum Frame
        SHAPE = 8
    .endenum
    link a6,#-4
    CallGem HideMouse
    movea.l #MouseShapeNow,a1
    movea.l #MouseShapeBefore,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    KeepWord:
    move.w [a1]+,[a0]+
    dbf d0,KeepWord
    move.w #MOUSE_SHAPE_WORDS,[a7]
    move.l [Frame::SHAPE,a6],-[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    move.w #MOUSE_SHAPE_WORDS,[a7]
    clr.w -[a7]
    move.w #VDI_POINTER_SHAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    movea.l [Frame::SHAPE,a6],a1
    movea.l #MouseShapeNow,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    CopyWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyWord
    CallGem ShowMouse
    ReturnGem 0
.endproc

;; Changes the mouse pointer: the AES's `graf_mouse`.
;; In: a7 = the stack, with the return address, the number of a shape or of what to do, a word, and the address of the
;;   shape for <OWN_POINTER>
;; Uses: d0-d2, a0-a2
.proc ChangeMouse
    .enum Frame
        LOCALS = -$4E
        COPY = -$4E
        PICTURE = -4
        CHOICE = 8
        SHAPE = $A
    .endenum
    ; D7: the number.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w [Frame::CHOICE,a6],d7
    cmp.w #OWN_POINTER,d7
    ble.w IsShape
    move.w d7,d0
    bra.w Choose
    Hide:
    CallGem HideMouse
    bra.w Done
    Show:
    CallGem ShowMouse
    bra.w Done

    ; The process's record gets the shape.
    Keep:
    movea.l #MouseShapeNow,a1
    movea.l [CurrentProcess],a0
    adda.l #ProcessRecord::MOUSE_SHAPE,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    KeepWord:
    move.w [a1]+,[a0]+
    dbf d0,KeepWord
    bra Done
    TakeKept:
    movea.l [CurrentProcess],a1
    adda.l #ProcessRecord::MOUSE_SHAPE,a1
    movea.l a6,a0
    adda.l #Frame::COPY,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    TakeWord:
    move.w [a1]+,[a0]+
    dbf d0,TakeWord
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    bsr.w SetMouseShape
    bra Done
    TakeBefore:
    movea.l #MouseShapeBefore,a1
    movea.l a6,a0
    adda.l #Frame::COPY,a0
    moveq #MOUSE_SHAPE_WORDS - 1,d0
    TakeWordBefore:
    move.w [a1]+,[a0]+
    dbf d0,TakeWordBefore
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    bsr.w SetMouseShape
    bra Done
    Choose:
    sub.w #HIDE_POINTER,d0
    cmp.w #LAST_POINTER - HIDE_POINTER,d0
    bhi Done
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MouseRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Done:
    bra Return
    IsShape:
    cmp.w #OWN_POINTER,d7
    beq SetIt
    pea [Frame::PICTURE,a6]
    move.w d7,-[a7]
    addq.w #ARROW_POINTER,[a7]
    move.w #SHAPE_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    adda.w #12,a7
    movea.l [Frame::PICTURE,a6],a0
    move.l [a0],[Frame::SHAPE,a6]
    SetIt:
    move.l [Frame::SHAPE,a6],[a7]
    bsr.w SetMouseShape
    Return:
    ReturnGem SAVED_D7
.endproc

;; Chooses the process for a click: with the left button alone, in <OwnedArea> its owner, on the desktop the owner of
;; window 0, and in the menu bar or on a window the screen manager. With other buttons it is the mouse's owner.
;; In: a7 = the stack, with the return address and the buttons, a word
;; Out: d0 = its <ProcessRecord>
;; Uses: d1-d2, a0-a2
.proc FindMouseOwner
    .enum Frame
        LOCALS = -6
        OWNER = -6
        PLACE = -2
        BUTTONS = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [MouseOwner],[Frame::OWNER,a6]
    cmpi.w #1,[Frame::BUTTONS,a6]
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
    move.l [AreaOwner],[Frame::OWNER,a6]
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
    SetOwner:
    move.l d0,[Frame::OWNER,a6]
    KeepBefore:
    move.l [Frame::OWNER,a6],d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc
.endif
