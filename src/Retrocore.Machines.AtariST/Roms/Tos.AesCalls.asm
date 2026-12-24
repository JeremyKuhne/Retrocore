; retrocore: style=strict
;; TOS: THE AES'S CALLS
;;
;; The choice of the AES's functions by their numbers, up to TOS 1.62. Tos.AesCallArrays.asm has the calls' start.

.if TOS_VERSION < $102

;; Does a call of the AES.
;; In: a7 = the stack, with the return address, the function's number, a word, the address of the program's
;;   <GlobalArray>, and the addresses of the arguments that are words, of the answers, and of the arguments that are
;;   addresses
;; Out: d0 = the first answer, a word. The others are at their address. Some functions don't set it, and it is 1 then.
;; Uses: d1-d2, a0-a2
.proc RunGemCall
    .enum Frame
        LOCALS = -$10
        TREE = -$10
        SHAPE = -$C
        BUTTONS = -8
        TIME = -4
        FUNCTION = 8
        GLOBALS = $A
        WORDS = $E
        ANSWERS = $12
        ADDRESSES = $16
    .endenum
    ; D7: the address of the <GlobalArray>. D6: the first answer.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::GLOBALS,a6],d7
    moveq #1,d6
    move.w [Frame::FUNCTION,a6],d0
    bra.w ChooseFunction

    ; 10, `appl_init`: fills in the <GlobalArray>. The version is $0120, and one program can run at a time.
    StartProgram:
    movea.l d7,a0
    move.l #$1200001,[a0]
    movea.l d7,a0
    addq.l #4,a0
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::PLANES,a0
    move.w [ScreenPlaneCount],[a0]
    movea.l d7,a0
    adda.l #$16,a0
    move.l #GemData,[a0]
    movea.l d7,a0
    adda.l #$1A,a0
    move.w [IconDrives],[a0]
    movea.l d7,a0
    adda.l #$1C,a0
    move.w [NoDrives],[a0]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],d6
    bra.w Return

    ; 11, `appl_read`, and 12, `appl_write`.
    Read:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    move.w #1,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    bra.w Return

    Write:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    move.w #2,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    bra.w Return

    ; 13, `appl_find`.
    FindProgram:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem FindProgramNumber
    move.w d0,d6
    bra.w Return

    ; 14, `appl_tplay`.
    Play:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem PlayEvents
    addq.l #6,a7
    bra.w Return

    ; 15, `appl_trecord`.
    Record:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RecordEvents
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 19, `appl_exit`: the accessories get to know it, the messages for the program are read and forgotten, and the
    ; other processes run once.
    EndProgram:
    CallGem CloseAccessories
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    beq LetOthers
    move.l #DiscardedMessages,[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::QUEUE_BYTES,a0],-[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #1,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    LetOthers:
    CallGem LetOthersRun
    bra.w Return

    ; 20, `evnt_keybd`.
    AwaitKey:
    CallGem WaitForKey
    move.w d0,d6
    bra.w Return

    ; 21, `evnt_button`.
    AwaitButton:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem WaitForButton
    addq.l #6,a7
    move.w d0,d6
    bra.w Return

    ; 22, `evnt_mouse`.
    AwaitPlace:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    CallGem WaitForPlace
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 23, `evnt_mesag`.
    AwaitMessage:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem WaitForMessage
    move.w d0,d6
    bra.w Return

    ; 24, `evnt_timer`.
    AwaitTime:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    CallGem WaitForTime
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 25, `evnt_multi`: the time's two words have the low one first, and the button's three make the long that
    ; <MatchButtons> takes.
    AwaitMany:
    movea.l [Frame::WORDS,a6],a0
    btst #5,[1,a0]
    beq PackButtons
    movea.l [Frame::WORDS,a6],a0
    move.w [$1E,a0],d0
    swap d0
    clr.w d0
    swap d0
    moveq #$10,d1
    asl.l d1,d0
    movea.l [Frame::WORDS,a6],a1
    move.w [$1C,a1],d1
    swap d1
    clr.w d1
    swap d1
    add.l d1,d0
    move.l d0,[Frame::TIME,a6]
    PackButtons:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],d0
    swap d0
    clr.w d0
    swap d0
    moveq #$10,d1
    asl.l d1,d0
    movea.l [Frame::WORDS,a6],a1
    move.w [4,a1],d1
    lsl.w #8,d1
    movea.l [Frame::WORDS,a6],a2
    move.w [6,a2],d2
    or.w d2,d1
    swap d1
    clr.w d1
    swap d1
    or.l d1,d0
    move.l d0,[Frame::BUTTONS,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l [Frame::TIME,a6],-[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addi.l #$12,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #8,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem WaitForEvents
    adda.l #$16,a7
    move.w d0,d6
    bra.w Return

    ; 26, `evnt_dclick`.
    SetClicks:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem SetClickSpeed
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 30, `menu_bar`.
    ShowMenu:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ShowMenuBar
    addq.l #4,a7
    bra.w Return

    ; 31, `menu_icheck`.
    CheckLine:
    clr.w [a7]
    clr.w -[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    move.w #ObjectState::CHECKED,-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    adda.l #$C,a7
    bra.w Return

    ; 32, `menu_ienable`: with the bit 15 of the object's number the line is drawn too.
    EnableLine:
    clr.w [a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],d0
    and.w #$8000,d0
    bne DrawLine
    clr.w -[a7]
    bra TestEnable
    DrawLine:
    move.w #1,-[a7]
    TestEnable:
    movea.l [Frame::WORDS,a6],a0
    tst.w [2,a0]
    beq Disable
    clr.w -[a7]
    bra ChangeLine
    Disable:
    move.w #1,-[a7]
    ChangeLine:
    move.w #ObjectState::DISABLED,-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    andi.w #$7FFF,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    adda.l #$C,a7
    bra.w Return

    ; 33, `menu_tnormal`.
    InvertTitle:
    move.w #1,[a7]
    move.w #1,-[a7]
    movea.l [Frame::WORDS,a6],a0
    tst.w [2,a0]
    beq Invert
    clr.w -[a7]
    bra ChangeTitle
    Invert:
    move.w #1,-[a7]
    ChangeTitle:
    move.w #ObjectState::SELECTED,-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    adda.l #$C,a7
    bra.w Return

    ; 34, `menu_text`: the new text goes to the place of the old one.
    SetLine:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[Frame::TREE,a6]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    movea.l #ScreenObject::DETAILS,a0
    movea.l [Frame::WORDS,a6],a1
    move.w [a1],d1
    mulu #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    move.l [0,a0,d1.l],-[a7]
    CallGem CopyText
    addq.l #4,a7
    bra.w Return

    ; 35, `menu_register`.
    RegisterName:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem RegisterAccessory
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 40, `objc_add`.
    AddChild:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem AddObject
    addq.l #6,a7
    bra.w Return

    ; 41, `objc_delete`.
    Remove:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RemoveObject
    addq.l #4,a7
    bra.w Return

    ; 42, `objc_draw`.
    Draw:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    bra.w Return

    ; 43, `objc_find`.
    Find:
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindObject
    adda.l #$A,a7
    move.w d0,d6
    bra.w Return

    ; 44, `objc_offset`.
    Place:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindObjectPlace
    adda.l #$A,a7
    bra.w Return

    ; 45, `objc_order`.
    Reorder:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ReorderObject
    addq.l #6,a7
    bra.w Return

    ; 46, `objc_edit`.
    Edit:
    movea.l [Frame::ANSWERS,a6],a0
    movea.l [Frame::WORDS,a6],a1
    move.w [4,a1],[2,a0]
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem EditField
    adda.l #$C,a7
    move.w d0,d6
    bra.w Return

    ; 47, `objc_change`.
    Change:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::WORDS,a6],a0
    move.w [$E,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [$C,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    bra.w Return

    ; 50, `form_do`.
    DoDialog:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RunDialog
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 51, `form_dial`.
    StartDialog:
    move.l [Frame::WORDS,a6],[a7]
    addi.l #$A,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem PrepareDialog
    addq.l #6,a7
    move.w d0,d6
    bra.w Return

    ; 52, `form_alert`.
    Alert:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 53, `form_error`.
    TellError:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem ShowGemdosError
    move.w d0,d6
    bra.w Return

    ; 54, `form_center`.
    Center:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    bra.w Return

    ; 55, `form_keybd`.
    DialogKey:
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::ANSWERS,a6],a0
    movea.l [Frame::WORDS,a6],a1
    move.w [2,a1],[4,a0]
    movea.l [Frame::ANSWERS,a6],a0
    movea.l [Frame::WORDS,a6],a1
    move.w [4,a1],[2,a0]
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #4,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem HandleDialogKey
    adda.l #$A,a7
    move.w d0,d6
    bra.w Return

    ; 56, `form_button`.
    DialogButton:
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem HandleDialogButton
    addq.l #8,a7
    move.w d0,d6
    bra.w Return

    ; 70, `graf_rubberbox`.
    RubberBox:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem DragRubberBox
    adda.l #$C,a7
    bra.w Return

    ; 71, `graf_dragbox`.
    Drag:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #8,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem DragBox
    adda.l #$10,a7
    bra.w Return

    ; 72, `graf_movebox`.
    Move:
    movea.l [Frame::WORDS,a6],a0
    move.w [$A,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [8,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem MoveBox
    adda.l #$A,a7
    bra.w Return

    ; 73, `graf_growbox`, and 74, `graf_shrinkbox`.
    Grow:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #8,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    CallGem GrowBox
    addq.l #4,a7
    bra.w Return
    Shrink:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #8,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    CallGem ShrinkBox
    addq.l #4,a7
    bra.w Return

    ; 75, `graf_watchbox`.
    Watch:
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem WatchObject
    addq.l #8,a7
    move.w d0,d6
    bra.w Return

    ; 76, `graf_slidebox`.
    Slide:
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem DragObject
    addq.l #8,a7
    move.w d0,d6
    bra.w Return

    ; 77, `graf_handle`.
    TellHandle:
    movea.l [Frame::ANSWERS,a6],a0
    move.w [LetterWidth],[2,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [LetterHeight],[4,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [BoxWidth],[6,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [BoxHeight],[8,a0]
    move.w [VdiHandle],d6
    bra.w Return
    TestWords:
    movea.l [Frame::WORDS,a6],a0
    cmpi.w #OWN_POINTER,[a0]
    bls TestOwn
    movea.l [Frame::WORDS,a6],a0
    cmpi.w #HIDE_POINTER,[a0]
    bne TestShow
    CallGem HideMouse
    TestShow:
    movea.l [Frame::WORDS,a6],a0
    cmpi.w #SHOW_POINTER,[a0]
    bne PointerChanged
    CallGem ShowMouse
    PointerChanged:
    bra ShapeDone
    TestOwn:
    movea.l [Frame::WORDS,a6],a0
    cmpi.w #OWN_POINTER,[a0]
    beq OwnShape
    move.l a6,[a7]
    addi.l #Frame::SHAPE,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    addq.w #3,[a7]
    move.w #$E,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::SHAPE,a6],a0
    move.l [a0],[Frame::SHAPE,a6]
    bra SetShape
    OwnShape:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[Frame::SHAPE,a6]
    SetShape:
    move.l [Frame::SHAPE,a6],[a7]
    CallGem SetMouseShape
    ShapeDone:
    bra.w Return

    ; 79, `graf_mkstate`.
    MouseState:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #8,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #6,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    CallGem ReadMouseState
    adda.l #$C,a7
    move.w d0,d6
    bra.w Return

    ; 80, `scrp_read`.
    ReadScrap:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem GetScrapPath
    bra.w Return

    ; 81, `scrp_write`.
    WriteScrap:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem SetScrapPath
    bra.w Return

    ; 90, `fsel_input`.
    ChooseFile:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RunFileSelector
    addq.l #8,a7
    bra.w Return

    ; 100, `wind_create`.
    NewWindow:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem CreateWindow
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 101, `wind_open`.
    Open:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem OpenWindow
    addq.l #2,a7
    bra.w Return

    ; 102, `wind_close`.
    Close:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem CloseWindow
    bra.w Return

    ; 103, `wind_delete`.
    Delete:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem DeleteWindow
    bra.w Return

    ; 104, `wind_get`.
    GetField:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem GetWindowField
    addq.l #4,a7
    bra.w Return

    ; 105, `wind_set`.
    SetField:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem SetWindowField
    addq.l #4,a7
    bra.w Return

    ; 106, `wind_find`.
    FindWindow:
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    move.w d0,d6
    bra.w Return

    ; 107, `wind_update`.
    Update:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem LockScreen
    bra.w Return

    ; 108, `wind_calc`.
    Calculate:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #8,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #6,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [$A,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [8,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem FindWindowSize
    adda.l #$18,a7
    bra.w Return

    ; 110, `rsrc_load`.
    LoadIt:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    move.l d7,-[a7]
    CallGem LoadResource
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 111, `rsrc_free`.
    FreeIt:
    move.l d7,[a7]
    CallGem FreeResource
    move.w d0,d6
    bra.w Return

    ; 112, `rsrc_gaddr`. <HandleGemCall> passes the address on.
    FindPart:
    move.l #FoundResource,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    move.l d7,-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.w d0,d6
    bra.w Return

    ; 113, `rsrc_saddr`.
    SetPart:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    move.l d7,-[a7]
    CallGem SetResource
    addq.l #8,a7
    move.w d0,d6
    bra.w Return

    ; 114, `rsrc_obfix`.
    ConvertPlace:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FixObject
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 120, `shel_read`.
    ReadShell:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ReadProgramToRun
    addq.l #4,a7
    move.w d0,d6
    bra.w Return

    ; 121, `shel_write`.
    WriteShell:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem SetProgramToRun
    adda.l #$A,a7
    move.w d0,d6
    bra.w Return

    ; 122, `shel_get`.
    GetText:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem GetDesktopText
    addq.l #4,a7
    move.w d0,d6
    bra Return

    ; 123, `shel_put`.
    PutText:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem PutDesktopText
    addq.l #4,a7
    move.w d0,d6
    bra Return

    ; 124, `shel_find`.
    FindFile:
    clr.l [a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindProgramFile
    addq.l #4,a7
    move.w d0,d6
    bra Return

    ; 125, `shel_envrn`.
    FindIt:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindVariable
    addq.l #4,a7
    move.w d0,d6
    bra Return
    Refuse:
    move.w #1,[a7]
    clr.l -[a7]
    move.w #$1B,-[a7]
    CallGem ShowSystemAlert
    addq.l #6,a7
    moveq #-1,d6
    bra Return
    ChooseFunction:
    sub.w #$A,d0
    cmp.w #$73,d0
    bhi Refuse
    asl.w #2,d0
    movea.w d0,a0
    adda.l #GemRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.else

;; Does a call of the AES.
;; In: a7 = the stack, with the return address, the function's number, a word, the address of the program's
;;   <GlobalArray>, and the addresses of the arguments that are words, of the answers, and of the arguments that are
;;   addresses
;; Out: d0 = the first answer, a word. The others are at their address. Some functions don't set it, and it is 1 then.
;; Uses: d1-d2, a0-a2
.proc RunGemCall
    .enum Frame
        LOCALS = -$14
        TREE = -$10
        SHAPE = -$C
        BUTTONS = -8
        TIME = -4
        FUNCTION = 8
        GLOBALS = $A
        WORDS = $E
        ANSWERS = $12
        ADDRESSES = $16
    .endenum
    ; D7: the address of the <GlobalArray>. D6: the first answer.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::GLOBALS,a6],d7
    moveq #1,d6
    move.w [Frame::FUNCTION,a6],d0
    bra.w ChooseFunction

    ; 10, `appl_init`: fills in the <GlobalArray>. The version is <AES_VERSION>, $0120 in TOS 1.02 and $0140 from TOS
    ; 1.04 to 1.62, and one program can run at a time.
    StartProgram:
    movea.l d7,a0
    move.l #AES_VERSION << 16 | 1,[a0]+
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::PLANES,a0
    move.w [ScreenPlaneCount],[a0]+
    move.l #GemData,[a0]+
    move.w [IconDrives],[a0]+
    move.w [NoDrives],[a0]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],d6
    bra.w Return

    ; 11, `appl_read`, and 12, `appl_write`.
    Read:
    moveq #EventKind::READ,d0
    bra PassIt
    Write:
    moveq #EventKind::WRITE,d0
    PassIt:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    move.w d0,-[a7]
    CallGem PassMessage
    bra.w Drop6

    ; 13, `appl_find`.
    FindProgram:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem FindProgramNumber
    move.w d0,d6
    bra.w Return

    ; 14, `appl_tplay`.
    Play:
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem PlayEvents
    bra.w Drop8

    ; 15, `appl_trecord`.
    Record:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RecordEvents
    move.w d0,d6
    bra.w Drop4

    ; 19, `appl_exit`: the accessories get to know it, the messages for the program are read and forgotten, and the
    ; other processes run once.
    EndProgram:
    CallGem CloseAccessories
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    beq LetOthers
    move.l #DiscardedMessages,[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::QUEUE_BYTES,a0],-[a7]
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #1,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    LetOthers:
    CallGem LetOthersRun
    bra.w Return

    ; 20, `evnt_keybd`.
    AwaitKey:
    CallGem WaitForKey
    move.w d0,d6
    bra.w Return

    ; 21, `evnt_button`.
    AwaitButton:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [2,a0],-[a7]
    move.w [a0],-[a7]
    CallGem WaitForButton
    move.w d0,d6
    bra.w Drop6

    ; 22, `evnt_mouse`.
    AwaitPlace:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    CallGem WaitForPlace
    move.w d0,d6
    bra.w Drop4

    ; 23, `evnt_mesag`.
    AwaitMessage:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem WaitForMessage
    move.w d0,d6
    bra.w Return

    ; 24, `evnt_timer`.
    AwaitTime:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    move.w [2,a0],-[a7]
    CallGem WaitForTime
    move.w d0,d6
    bra.w Drop2

    ; 25, `evnt_multi`: the time's two words have the low one first, and the button's three make the long that
    ; <MatchButtons> takes.
    AwaitMany:
    movea.l [Frame::WORDS,a6],a0
    btst #5,[1,a0]
    beq PackButtons
    movea.l [Frame::WORDS,a6],a0
    clr.l d0
    move.w [$1E,a0],d0
    swap d0
    move.w [$1C,a0],d0
    move.l d0,[Frame::TIME,a6]
    PackButtons:
    movea.l [Frame::WORDS,a6],a0
    clr.l d0
    move.w [2,a0],d0
    swap d0
    clr.l d1
    move.w [4,a0],d1
    lsl.w #8,d1
    move.w [6,a0],d2
    or.w d2,d1
    and.l #$FFFF,d1
    or.l d1,d0
    move.l d0,[Frame::BUTTONS,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l [Frame::TIME,a6],-[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addi.l #$12,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #8,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem WaitForEvents
    move.w d0,d6
    adda.l #$16,a7
    bra.w Return

    ; 26, `evnt_dclick`.
    SetClicks:
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    CallGem SetClickSpeed
    move.w d0,d6
    bra.w Drop4

    ; 30, `menu_bar`.
    ShowMenu:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ShowMenuBar
    bra.w Drop4

    ; 31, `menu_icheck`.
    CheckLine:
    clr.l -[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [2,a0],-[a7]
    move.w #ObjectState::CHECKED,-[a7]
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    bra.w Drop14

    ; 32, `menu_ienable`: with the bit 15 of the object's number the line is drawn too.
    EnableLine:
    clr.w [a7]
    movea.l [Frame::WORDS,a6],a0
    clr.w d0
    move.w [a0],d0
    and.w #$8000,d0
    bne DrawLine
    clr.w -[a7]
    bra TestEnable
    DrawLine:
    move.w #1,-[a7]
    TestEnable:
    movea.l [Frame::WORDS,a6],a0
    tst.w [2,a0]
    beq Disable
    clr.w -[a7]
    bra ChangeLine
    Disable:
    move.w #1,-[a7]
    ChangeLine:
    move.w #ObjectState::DISABLED,-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    andi.w #$7FFF,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    bra.w Drop12

    ; 33, `menu_tnormal`.
    InvertTitle:
    move.l #1 << 16 | 1,-[a7]
    movea.l [Frame::WORDS,a6],a0
    tst.w [2,a0]
    beq Invert
    clr.w -[a7]
    bra ChangeTitle
    Invert:
    move.w #1,-[a7]
    ChangeTitle:
    move.w #ObjectState::SELECTED,-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObjectState
    bra.w Drop14

    ; 34, `menu_text`: the new text goes to the place of the old one.
    SetLine:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[Frame::TREE,a6]
    move.l [4,a0],[a7]
    movea.l #ScreenObject::DETAILS,a0
    movea.l [Frame::WORDS,a6],a1
    clr.w d1
    move.w [a1],d1
    mulu #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    move.l [0,a0,d1.l],-[a7]
    CallGem CopyText
    bra.w Drop4

    ; 35, `menu_register`.
    RegisterName:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem RegisterAccessory
    move.w d0,d6
    bra.w Drop2

    ; 40, `objc_add`.
    AddChild:
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem AddObject
    bra.w Drop8

    ; 41, `objc_delete`.
    Remove:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RemoveObject
    bra.w Drop4

    ; 42, `objc_draw`.
    Draw:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem DrawObjects
    bra.w Drop8

    ; 43, `objc_find`.
    Find:
    movea.l [Frame::WORDS,a6],a0
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindObject
    move.w d0,d6
    bra.w Drop12

    ; 44, `objc_offset`.
    Place:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindObjectPlace
    bra.w Drop10

    ; 45, `objc_order`.
    Reorder:
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ReorderObject
    bra.w Drop8

    ; 46, `objc_edit`.
    Edit:
    movea.l [Frame::ANSWERS,a6],a0
    movea.l [Frame::WORDS,a6],a1
    move.w [4,a1],[2,a0]
    move.w [6,a1],[a7]
    move.l a0,-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem EditField
    move.w d0,d6
    bra.w Drop14

    ; 47, `objc_change`.
    Change:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::WORDS,a6],a0
    move.l [$C,a0],-[a7]
    move.w [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem ChangeObject
    bra.w Drop10

    ; 50, `form_do`.
    DoDialog:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem RunDialog
    move.w d0,d6
    bra.w Drop4

    ; 51, `form_dial`.
    StartDialog:
    move.l [Frame::WORDS,a6],[a7]
    addi.l #$A,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem PrepareDialog
    .if TOS_VERSION < $104
    move.w d0,d6
    .endif
    bra.w Drop6

    ; 52, `form_alert`.
    Alert:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem ShowAlert
    move.w d0,d6
    bra.w Drop2

    ; 53, `form_error`.
    TellError:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem ShowGemdosError
    move.w d0,d6
    bra.w Return

    ; 54, `form_center`.
    Center:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem CenterDialog
    bra.w Drop4

    ; 55, `form_keybd`.
    DialogKey:
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    movea.l [Frame::ANSWERS,a6],a0
    movea.l [Frame::WORDS,a6],a1
    move.w [2,a1],[4,a0]
    move.w [4,a1],[2,a0]
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #4,[a7]
    move.w [a1],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem HandleDialogKey
    move.w d0,d6
    bra.w Drop10

    ; 56, `form_button`.
    DialogButton:
    move.l #DesktopArea,[a7]
    CallGem SetDrawingArea
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem HandleDialogButton
    move.w d0,d6
    bra.w Drop8

    ; 70, `graf_rubberbox`.
    RubberBox:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    CallGem DragRubberBox
    bra.w Drop12

    ; 71, `graf_dragbox`.
    Drag:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #4,[a7]
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    addq.l #8,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    CallGem DragBox
    bra.w Drop16

    ; 72, `graf_movebox`.
    Move:
    movea.l [Frame::WORDS,a6],a0
    move.w [$A,a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [6,a0],-[a7]
    move.l [2,a0],-[a7]
    move.w [a0],-[a7]
    CallGem MoveBox
    bra.w Drop10

    ; 73, `graf_growbox`, and 74, `graf_shrinkbox`.
    Grow:
    movea.l #GrowBox,a0
    bra GrowOrShrink
    Shrink:
    movea.l #ShrinkBox,a0
    GrowOrShrink:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #8,[a7]
    move.l [Frame::WORDS,a6],-[a7]
    jsr [a0]
    bra.w Drop4

    ; 75, `graf_watchbox`.
    Watch:
    movea.l [Frame::WORDS,a6],a0
    move.w [6,a0],[a7]
    move.l [2,a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem WatchObject
    move.w d0,d6
    bra.w Drop8

    ; 76, `graf_slidebox`.
    Slide:
    movea.l [Frame::WORDS,a6],a0
    move.w [4,a0],[a7]
    move.l [a0],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem DragObject
    move.w d0,d6
    bra.w Drop8

    ; 77, `graf_handle`.
    TellHandle:
    movea.l [Frame::ANSWERS,a6],a0
    addq.l #2,a0
    move.w [LetterWidth],[a0]+
    move.w [LetterHeight],[a0]+
    move.w [BoxWidth],[a0]+
    move.w [BoxHeight],[a0]
    move.w [VdiHandle],d6
    bra.w Return
    .if TOS_VERSION >= $104

    ; 78, `graf_mouse`: the shape number, 255 for the program's own at the address, 256 to hide the pointer, or 257 to
    ; show it. While the AES has the pointer for itself, that is ended for the change, and the AES takes the new state
    ; as the one to come back to.
    ChangePointer:
    tst.l [KeptMouseShape]
    beq TestWords
    clr.w [a7]
    CallGem TakePointer
    st [KeptMouseShape]
    .endif
    TestWords:
    movea.l [Frame::WORDS,a6],a0
    cmpi.w #OWN_POINTER,[a0]
    bls TestOwn
    cmpi.w #HIDE_POINTER,[a0]
    bne TestShow
    CallGem HideMouse, HideMouse2
    bra TakeItAgain
    TestShow:
    cmpi.w #SHOW_POINTER,[a0]
    bne TakeItAgain
    CallGem ShowMouse
    bra TakeItAgain
    TestOwn:
    cmpi.w #OWN_POINTER,[a0]
    beq OwnShape
    pea [Frame::SHAPE,a6]
    move.w [a0],-[a7]
    addq.w #3,[a7]
    move.w #14,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    adda.l #$C,a7
    movea.l [Frame::SHAPE,a6],a0
    move.l [a0],[Frame::SHAPE,a6]
    bra SetShape
    OwnShape:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[Frame::SHAPE,a6]
    SetShape:
    move.l [Frame::SHAPE,a6],[a7]
    CallGem SetMouseShape
    TakeItAgain:
    .if TOS_VERSION >= $104
    tst.b [KeptMouseShape]
    beq.w Return
    move.w #1,[a7]
    CallGem TakePointer
    .endif
    bra.w Return

    ; 79, `graf_mkstate`.
    MouseState:
    move.l [Frame::ANSWERS,a6],d0
    move.l d0,[a7]
    addq.l #8,[a7]
    move.l d0,-[a7]
    addq.l #6,[a7]
    move.l d0,-[a7]
    addq.l #4,[a7]
    move.l d0,-[a7]
    addq.l #2,[a7]
    CallGem ReadMouseState
    move.w d0,d6
    bra.w Drop12

    ; 80, `scrp_read`.
    ReadScrap:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem GetScrapPath
    bra.w Return

    ; 81, `scrp_write`.
    WriteScrap:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    CallGem SetScrapPath
    bra.w Return

    ; 90, `fsel_input`, and from TOS 1.04 on 91, `fsel_exinput`, with the program's title in place of the usual one.
    ChooseFile:
    .if TOS_VERSION < $104
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    .else
    move.l [SelectorTitle],-[a7]
    .endif
    movea.l [Frame::ADDRESSES,a6],a0
    .if TOS_VERSION >= $104
    bra RunSelector
    ChooseTitled:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [8,a0],-[a7]
    RunSelector:
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    .endif
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    CallGem RunFileSelector
    .if TOS_VERSION < $104
    bra.w Drop8
    .else
    move.w d0,d6
    bra.w Drop16
    .endif

    ; 100, `wind_create`.
    NewWindow:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem CreateWindow
    move.w d0,d6
    bra.w Drop2

    ; 101, `wind_open`.
    Open:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],-[a7]
    CallGem OpenWindow
    bra.w Drop2

    ; 102, `wind_close`.
    Close:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem CloseWindow
    bra.w Return

    ; 103, `wind_delete`.
    Delete:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem DeleteWindow
    bra.w Return

    ; 104, `wind_get`.
    GetField:
    move.l [Frame::ANSWERS,a6],[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    CallGem GetWindowField
    bra.w Drop4

    ; 105, `wind_set`.
    SetField:
    move.l [Frame::WORDS,a6],[a7]
    addq.l #4,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    CallGem SetWindowField
    bra.w Drop4

    ; 106, `wind_find`.
    FindWindow:
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    CallGem FindWindowAt
    move.w d0,d6
    bra.w Drop4

    ; 107, `wind_update`.
    Update:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    CallGem LockScreen
    bra.w Return

    ; 108, `wind_calc`.
    Calculate:
    move.l [Frame::ANSWERS,a6],d0
    move.l d0,[a7]
    addq.l #8,[a7]
    move.l d0,-[a7]
    addq.l #6,[a7]
    move.l d0,-[a7]
    addq.l #4,[a7]
    move.l d0,-[a7]
    addq.l #2,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [8,a0],-[a7]
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    CallGem FindWindowSize
    adda.l #$18,a7
    .if TOS_VERSION >= $104
    bra.w Return

    ; 109, `wind_new`.
    Renew:
    CallGem ResetWindows
    move.w d0,d6
    .endif
    bra.w Return

    ; 110, `rsrc_load`.
    LoadIt:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    move.l d7,-[a7]
    CallGem LoadResource
    move.w d0,d6
    bra.w Drop4

    ; 111, `rsrc_free`.
    FreeIt:
    move.l d7,[a7]
    CallGem FreeResource
    move.w d0,d6
    bra.w Return

    ; 112, `rsrc_gaddr`. <HandleGemCall> passes the address on.
    FindPart:
    move.l #FoundResource,[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    move.l d7,-[a7]
    CallGem FindResource
    move.w d0,d6
    bra.w Drop8

    ; 113, `rsrc_saddr`.
    SetPart:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [a0],-[a7]
    move.l d7,-[a7]
    CallGem SetResource
    move.w d0,d6
    bra.w Drop8

    ; 114, `rsrc_obfix`.
    ConvertPlace:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FixObject
    move.w d0,d6
    bra.w Drop4

    ; 120, `shel_read`.
    ReadShell:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    move.l [a0],-[a7]
    CallGem ReadProgramToRun
    move.w d0,d6
    bra.w Drop4

    ; 121, `shel_write`.
    WriteShell:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    move.l [a0],-[a7]
    movea.l [Frame::WORDS,a6],a0
    move.l [2,a0],-[a7]
    move.w [a0],-[a7]
    CallGem SetProgramToRun
    move.w d0,d6
    bra.w Drop10

    ; 122, `shel_get`.
    GetText:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem GetDesktopText
    move.w d0,d6
    BranchOver bra, Drop4

    ; 123, `shel_put`.
    PutText:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem PutDesktopText
    move.w d0,d6
    bra Drop4

    ; 124, `shel_find`.
    FindFile:
    clr.l [a7]
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [a0],-[a7]
    CallGem FindProgramFile
    move.w d0,d6
    bra Drop4

    ; 125, `shel_envrn`.
    FindIt:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [4,a0],[a7]
    move.l [a0],-[a7]
    CallGem FindVariable
    move.w d0,d6
    bra Drop4

    ; A function that the AES doesn't have.
    Refuse:
    move.l #1,-[a7]
    .if TOS_VERSION < $104
    move.l #BAD_CALL_ALERT << 16,-[a7]
    .else
    move.w #0,-[a7]
    move.w [BadCallAlert],-[a7]
    .endif
    CallGem ShowSystemAlert
    addq.w #8,a7
    moveq #-1,d6
    bra Return
    ChooseFunction:
    sub.w #10,d0
    cmp.w #115,d0
    bhi Refuse
    asl.w #2,d0
    movea.w d0,a0
    adda.l #GemRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The arguments' bytes are taken off the stack.
    Drop16:
    tst.w [a7]+
    Drop14:
    tst.w [a7]+
    Drop12:
    tst.w [a7]+
    Drop10:
    tst.w [a7]+
    Drop8:
    tst.w [a7]+
    Drop6:
    tst.w [a7]+
    Drop4:
    tst.w [a7]+
    Drop2:
    tst.w [a7]+
    Return:
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.endif
