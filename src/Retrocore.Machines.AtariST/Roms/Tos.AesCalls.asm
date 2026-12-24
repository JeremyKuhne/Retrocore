; retrocore: style=strict
;; TOS 1.04: THE AES'S CALLS
;;
;; The AES's calls from programs, and the functions for programs (`appl_`) and events (`evnt_`). A call's arrays are
;; copied into the frame of <HandleGemCall>, and <RunGemCall> hands what they have to the function's routine.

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

    ; 10, `appl_init`: fills in the <GlobalArray>. The version is $0140, and one program can run at a time.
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

    ; 78, `graf_mouse`: the shape number, 255 for the program's own at the address, 256 to hide the pointer, or 257 to
    ; show it. While the AES has the pointer for itself, that is ended for the change, and the AES takes the new state
    ; as the one to come back to.
    ChangePointer:
    tst.l [KeptMouseShape]
    beq TestWords
    clr.w [a7]
    CallGem TakePointer
    st [KeptMouseShape]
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
    tst.b [KeptMouseShape]
    beq.w Return
    move.w #1,[a7]
    CallGem TakePointer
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

    ; 90, `fsel_input`, with the usual title, and 91, `fsel_exinput`, with the program's.
    ChooseFile:
    move.l [SelectorTitle],-[a7]
    movea.l [Frame::ADDRESSES,a6],a0
    bra RunSelector
    ChooseTitled:
    movea.l [Frame::ADDRESSES,a6],a0
    move.l [8,a0],-[a7]
    RunSelector:
    move.l [Frame::ANSWERS,a6],-[a7]
    addq.l #2,[a7]
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    CallGem RunFileSelector
    move.w d0,d6
    bra.w Drop16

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
    bra.w Return

    ; 109, `wind_new`.
    Renew:
    CallGem ResetWindows
    move.w d0,d6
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
    move.w #0,-[a7]
    move.w [BadCallAlert],-[a7]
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

;; Does a call of the AES with the arrays of a program. The counts in the <GemControl> aren't checked against the room
;; in the frame. An answer that is an address is only given for the function 112, `rsrc_gaddr`.
;; In: a7 = the stack, with the return address and the address of the <GemArguments>
;; Uses: d0-d2, a0-a2
.proc HandleGemCall
    .enum Frame
        LOCALS = -$42
        ADDRESSES = -$3E
        ANSWERS = -$36
        WORDS = -$28
        FUNCTION = -8
        WORD_COUNT = -6
        ANSWER_COUNT = -4
        ADDRESS_COUNT = -2
        ARGUMENTS = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w #4,[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [a0],-[a7]
    pea [Frame::FUNCTION,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    tst.w [Frame::WORD_COUNT,a6]
    beq CopyAddresses
    move.w [Frame::WORD_COUNT,a6],[a7]
    movea.l #GemArguments::WORDS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    pea [Frame::WORDS,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    CopyAddresses:
    tst.w [Frame::ADDRESS_COUNT,a6]
    beq DoIt
    clr.w d0
    move.w [Frame::ADDRESS_COUNT,a6],d0
    lsl.w #1,d0
    move.w d0,[a7]
    movea.l #GemArguments::ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    pea [Frame::ADDRESSES,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    DoIt:
    pea [Frame::ADDRESSES,a6]
    pea [Frame::ANSWERS,a6]
    pea [Frame::WORDS,a6]
    movea.l #GemArguments::GLOBAL,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    move.w [Frame::FUNCTION,a6],-[a7]
    CallNear RunGemCall
    adda.l #$12,a7
    move.w d0,[Frame::ANSWERS,a6]
    tst.w [Frame::ANSWER_COUNT,a6]
    beq TestAddress
    move.w [Frame::ANSWER_COUNT,a6],[a7]
    pea [Frame::ANSWERS,a6]
    movea.l #GemArguments::ANSWERS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    TestAddress:
    cmpi.w #GET_RESOURCE_CALL,[Frame::FUNCTION,a6]
    bne Return
    movea.l #GemArguments::ANSWERED_ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    movea.l [0,a0,a1.l],a0
    move.l [FoundResource],[a0]
    Return:
    ReturnGem 0
.endproc

;; Reads from a process's queue or writes to it, and waits until that is possible.
;; In: a7 = the stack, with the return address, <EventKind::READ> or <EventKind::WRITE>, a word, and a <QueueRequest> in
;;   its full size
;; Uses: d0-d2, a0-a2
.proc PassMessage
    .enum Frame
        KIND = 8
        REQUEST = $A
    .endenum
    link a6,#-4
    pea [Frame::REQUEST,a6]
    move.w [Frame::KIND,a6],-[a7]
    CallGem AwaitOne
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Finds a process by its name.
;; In: a7 = the stack, with the return address and the address of the name, 8 characters and an end
;; Out: d0 = its number, or -1 when there is none, a word
;; Uses: d1-d2, a0-a2
.proc FindProgramNumber
    .enum Frame
        LOCALS = -$A
        NAME_COPY = -$A
        NAME = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.l [Frame::NAME,a6],[a7]
    pea [Frame::NAME_COPY,a6]
    CallGem CopyText
    addq.l #4,a7
    clr.w [a7]
    pea [Frame::NAME_COPY,a6]
    CallGem FindProcess
    addq.l #4,a7
    movea.l d0,a5
    move.l a5,d0
    beq AnswerNone
    move.w [ProcessRecord::ID,a5],d0
    bra Return
    AnswerNone:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Plays events that <RecordEvents> has recorded: has the calls made that the interrupts would have asked for.
;;
;; A recorded time counts the timer's interrupts, but it is taken for milliseconds here, so that all times get too
;; short. None is shorter than an interrupt.
;; In: a7 = the stack, with the return address, the events' address, their number, a word, and the speed, a word, with
;;   100 for that of the recording
;; Uses: d0-d2, a0-a2
.proc PlayEvents
    .enum Frame
        LOCALS = -$C
        EVENT_ADDRESS = -$C
        EVENT = -8
        ARGUMENT = -4
        EVENTS = 8
        COUNT = $C
        SPEED = $E
    .endenum
    ; D7: the address of the next event. D6: its number.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    lea [Frame::EVENT,a6],a0
    move.l a0,[Frame::EVENT_ADDRESS,a6]
    CallGem GiveWay
    clr.w [PlaysEvents]
    move.w [GemMouseX],[PlayStartX]
    move.w [GemMouseY],[PlayStartY]
    clr.w d6
    bra.w TestNext
    PlayNext:
    move.w #8,[a7]
    move.l d7,-[a7]
    move.l [Frame::EVENT_ADDRESS,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.l #8,d7
    move.l [Frame::EVENT,a6],d0
    bra.w ChooseKind
    PlayTime:
    move.w [Frame::SPEED,a6],d0
    ext.l d0
    move.l d0,-[a7]
    move.l #$64,-[a7]
    move.l [Frame::ARGUMENT,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    CallGem WaitForTime
    clr.l [Frame::EVENT,a6]
    bra.w MakeCall

    ; At the first movement the VDI's routines for the mouse are switched off, so that the real one does nothing.
    PlayMove:
    tst.w [PlaysEvents]
    bne MoveMouse
    clr.w [a7]
    move.l #IgnorePointer,-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    clr.l [a7]
    move.w #VDI_POINTER_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.l #PointerRoutine,[a7]
    CallGem GetSecondVdiAddress
    clr.w [a7]
    move.l #IgnorePointer,-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    clr.l [a7]
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.l #OldMoveRoutine,[a7]
    CallGem GetSecondVdiAddress
    MoveMouse:
    move.l #HandleMouse,[Frame::EVENT,a6]
    move.w #1,[PlaysEvents]
    bra MakeCall
    PlayButton:
    move.l #HandleButtons,[Frame::EVENT,a6]
    bra MakeCall
    PlayKey:
    move.l #HandleTypedKey,[Frame::EVENT,a6]
    bra MakeCall
    ChooseKind:
    tst.w d0
    beq.w PlayTime
    cmp.w #1,d0
    beq PlayButton
    cmp.w #2,d0
    BranchOver beq, PlayMove
    cmp.w #3,d0
    beq PlayKey
    MakeCall:
    tst.l [Frame::EVENT,a6]
    beq LetOthers
    move.l [Frame::ARGUMENT,a6],[a7]
    move.l [Frame::EVENT,a6],-[a7]
    CallGem AddPendingCall
    addq.l #4,a7
    LetOthers:
    CallGem GiveWay
    addq.w #1,d6
    TestNext:
    cmp.w [Frame::COUNT,a6],d6
    blt.w PlayNext
    tst.w [PlaysEvents]
    beq Return
    move.l [PointerRoutine],[a7]
    CallGem SetFirstVdiAddress
    clr.l [a7]
    move.w #VDI_POINTER_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    clr.w [a7]
    move.l [OldMoveRoutine],-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    clr.l [a7]
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    clr.w [PlaysEvents]
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Records what the user does, until the room is used up or Control and `\` are pressed. The recorded calls
;; (<PendingCall>) then get a number for their routine: 0 for a time, 1 for the mouse's buttons, 2 for its movements,
;; and 3 for a key.
;; In: a7 = the stack, with the return address, the address for the events, and how many fit there, a word
;; Out: d0 = how many there are
;; Uses: d1-d2, a0-a2
.proc RecordEvents
    .enum Frame
        LOCALS = -4
        ROUTINE = -4
        EVENTS = 8
        ROOM = $C
    .endenum
    ; D7: the address of the events. D6: their count.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    move.w [Frame::ROOM,a6],d6
    CallGem LockInterrupts
    move.w #1,[IsRecording]
    move.w d6,[RecordRoom]
    move.l d7,[RecordAddress]
    CallGem UnlockInterrupts
    bra TestEnd

    ; It looks every 100 milliseconds.
    WaitMore:
    move.l #$64,[a7]
    CallGem WaitForTime
    TestEnd:
    tst.w [IsRecording]
    bne WaitMore
    CallGem LockInterrupts
    clr.w [IsRecording]
    clr.w [RecordRoom]
    move.l [RecordAddress],d0
    sub.l d7,d0
    move.w d0,d6
    ext.l d6
    divs #8,d6
    clr.l [RecordAddress]
    CallGem UnlockInterrupts
    clr.w d5
    bra TestNext

    ; Any other routine would count as a time.
    ConvertNext:
    clr.l d4
    movea.l d7,a0
    move.l [a0],[Frame::ROUTINE,a6]
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleTicks,d0
    bne TestMove
    clr.l d4
    TestMove:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleMouse,d0
    bne TestKey
    moveq #2,d4
    TestKey:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleTypedKey,d0
    bne TestButton
    moveq #3,d4
    TestButton:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleButtons,d0
    bne KeepKind
    moveq #1,d4
    KeepKind:
    movea.l d7,a0
    move.l d4,[a0]
    addq.l #8,d7
    addq.w #1,d5
    TestNext:
    cmp.w d6,d5
    blt ConvertNext
    move.w d6,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells about the mouse: its place, which is the one at the last change of the buttons when that hasn't been told yet,
;; the buttons of the event, and the keys Shift, Control and Alternate.
;; In: a7 = the stack, with the return address and the address for these four words
;; Uses: d0-d2, a0-a2
.proc TellMouse
    .enum Frame
        ANSWERS = 8
    .endenum
    link a6,#-4
    tst.w [ButtonChanges]
    beq TellPlaceNow
    movea.l [Frame::ANSWERS,a6],a0
    move.w [MouseXBefore],[a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [MouseYBefore],[2,a0]
    bra TellButtonsToo
    TellPlaceNow:
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemMouseX],[a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemMouseY],[2,a0]
    TellButtonsToo:
    movea.l [Frame::ANSWERS,a6],a0
    move.w [AnsweredButtons],[4,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [ShiftKeysNow],[6,a0]
    clr.w [ButtonChanges]
    ReturnGem 0
.endproc

;; Waits for one event.
;; In: a7 = the stack, with the return address, the <EventKind>, a word, and its argument, a long
;; Out: d0 = the event's answer
;; Uses: d1-d2, a0-a2
.proc AwaitOne
    .enum Frame
        LOCALS = -6
        EVENT = -2
        KIND = 8
        ARGUMENT = $A
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::ARGUMENT,a6],[a7]
    move.w [Frame::KIND,a6],-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::EVENT,a6]
    move.w d0,[a7]
    CallGem AwaitEvents
    move.w [Frame::EVENT,a6],[a7]
    CallGem TakeEvent
    ReturnGem 0
.endproc

;; Waits for a key: the AES's `evnt_keybd`.
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
.proc WaitForKey
    link a6,#-4
    clr.l [a7]
    move.w #EventKind::KEY,-[a7]
    CallNearest AwaitOne
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Waits for the mouse's buttons: the AES's `evnt_button`.
;; In: a7 = the stack, with the return address, the number of the clicks, with $100 more to wait until the buttons
;;   aren't as told, the buttons that count, and their state, three words, and the address for what <TellMouse> tells
;; Out: d0 = the number of the clicks
;; Uses: d1-d2, a0-a2
.proc WaitForButton
    .enum Frame
        LOCALS = -$A
        WANTED = -6
        ANSWER = -2
        CLICKS = 8
        MASK = $A
        STATE = $C
        ANSWERS = $E
    .endenum
    link a6,#Frame::LOCALS
    clr.l d0
    move.w [Frame::CLICKS,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.w [Frame::MASK,a6],d1
    lsl.w #8,d1
    or.w [Frame::STATE,a6],d1
    swap d1
    clr.w d1
    swap d1
    or.l d1,d0
    move.l d0,[Frame::WANTED,a6]
    move.l [Frame::WANTED,a6],[a7]
    move.w #EventKind::BUTTON,-[a7]
    CallNearest AwaitOne
    addq.l #2,a7
    move.w d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    move.w [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Waits until the mouse enters or leaves a rectangle: the AES's `evnt_mouse`.
;; In: a7 = the stack, with the return address, the address of the word and the rectangle for <EventKind::PLACE>, and
;;   the address for what <TellMouse> tells, whose buttons are those of now
;; Out: d0 = 0 when it was so at once, and otherwise the height of the rectangle, which <EventBlock::ANSWER> has kept, a
;;   word
;; Uses: d1-d2, a0-a2
.proc WaitForPlace
    .enum Frame
        LOCALS = -6
        ANSWER = -2
        PLACE = 8
        ANSWERS = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PLACE,a6],[a7]
    move.w #EventKind::PLACE,-[a7]
    CallNear AwaitOne
    addq.l #2,a7
    move.w d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemButtons],[4,a0]
    move.w [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Waits for a message of 16 bytes: the AES's `evnt_mesag`.
;; In: a7 = the stack, with the return address and the address for it
;; Uses: d0-d2, a0-a2
.proc WaitForMessage
    .enum Frame
        MESSAGE = 8
    .endenum
    link a6,#-4
    clr.w [StepIsSent]
    move.l [Frame::MESSAGE,a6],[a7]
    move.w #16,-[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #EventKind::READ,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Waits: the AES's `evnt_timer`.
;; In: a7 = the stack, with the return address and the time in milliseconds, a long
;; Uses: d0-d2, a0-a2
.proc WaitForTime
    .enum Frame
        TIME = 8
    .endenum
    link a6,#-4
    move.w [TickLength],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::TIME,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    move.w #EventKind::TIME,-[a7]
    CallNear AwaitOne
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Whether the mouse belongs to the process that runs, and is where the process waits for it.
;; In: a7 = the stack, with the return address and the address of the word and the rectangle for <EventKind::PLACE>
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
.proc TestPlace
    .enum Frame
        PLACE = 8
    .endenum
    ; A5: the place.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PLACE,a6],a5
    move.l [CurrentProcess],d0
    cmp.l [MouseOwner],d0
    bne AnswerNo
    pea [2,a5]
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    addq.l #8,a7
    cmp.w [a5],d0
    beq AnswerNo
    moveq #1,d0
    bra Return
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Waits until one of several events happens: the AES's `evnt_multi`.
;;
;; What is so already is told at once, for all events together. Only when nothing is, it waits, and then the first that
;; happens ends that. A message has come when the queue has any bytes, and a time of 0 has always passed.
;; In: a7 = the stack, with the return address, the events, <GemEvent>, a word, the addresses of the words and
;;   rectangles for <GemEvent::PLACE_1> and <GemEvent::PLACE_2>, the time in milliseconds, a long, what <MatchButtons>
;;   takes, a long, the address for the message, and the address for the answers: what <TellMouse> tells, the key, and
;;   the number of the clicks, six words
;; Out: d0 = the events that have happened, a word
;; Uses: d1-d2, a0-a2
.proc WaitForEvents
    .enum Frame
        LOCALS = -$16
        TIMER_EVENT = -$16
        MESSAGE_EVENT = -$14
        PLACE_2_EVENT = -$12
        PLACE_1_EVENT = -$10
        BUTTON_EVENT = -$E
        KEY_EVENT = -$C
        STARTED = -$A
        REQUEST_PROCESS = -8
        REQUEST_BYTES = -6
        REQUEST_ADDRESS = -4
        EVENTS = 8
        PLACE_1 = $A
        PLACE_2 = $E
        TIME = $12
        BUTTONS = $16
        MESSAGE = $1A
        ANSWERS = $1E
    .endenum
    ; D7: the events that are asked for. D5: those that have happened. D6: the bits of the <EventBlock> records that
    ; have happened.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    move.w [Frame::EVENTS,a6],d7
    movea.l [Frame::PLACE_1,a6],a5
    clr.w d0
    move.w d0,[Frame::TIMER_EVENT,a6]
    move.w d0,[Frame::MESSAGE_EVENT,a6]
    move.w d0,[Frame::PLACE_2_EVENT,a6]
    move.w d0,[Frame::PLACE_1_EVENT,a6]
    move.w d0,[Frame::BUTTON_EVENT,a6]
    move.w d0,[Frame::KEY_EVENT,a6]
    move.w d0,[Frame::STARTED,a6]
    move.w d0,d5
    CallGem ReadKeyboard
    CallGem RunPendingCalls
    btst #0,d7
    beq TestButton
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::INPUT,a0],a4
    adda.l #ProcessInput::KEYS,a4
    tst.w [ProcessInput::KEY_COUNT - ProcessInput::KEYS,a4]
    beq TestButton
    move.l a4,[a7]
    CallGem TakeTypedKey
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[8,a0]
    or.w #1,d5

    ; With two changes of the buttons or more since the last answer, the state before the last one counts first.
    TestButton:
    btst #1,d7
    BranchOver beq, TestPlace1
    move.l [CurrentProcess],d0
    cmp.l [MouseOwner],d0
    bne TestPlace1
    cmpi.w #1,[ButtonChanges]
    ble TestButtonsNow
    move.l [Frame::BUTTONS,a6],[a7]
    move.w [ButtonsBefore],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TestButtonsNow
    move.w [ButtonsBefore],[AnsweredButtons]
    or.w #2,d5
    movea.l [Frame::ANSWERS,a6],a0
    move.w [ClicksBefore],[$A,a0]
    bra TestPlace1
    TestButtonsNow:
    move.l [Frame::BUTTONS,a6],[a7]
    move.w [GemButtons],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TestPlace1
    move.w [GemButtons],[AnsweredButtons]
    or.w #2,d5
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemClicks],[$A,a0]
    TestPlace1:
    btst #2,d7
    beq TestPlace2
    move.l a5,[a7]
    CallNear TestPlace
    tst.w d0
    beq TestPlace2
    or.w #4,d5
    TestPlace2:
    btst #3,d7
    beq TestTime
    move.l [Frame::PLACE_2,a6],[a7]
    CallNear TestPlace
    tst.w d0
    beq TestTime
    or.w #8,d5
    TestTime:
    btst #5,d7
    beq TestMessage
    tst.w [Frame::STARTED,a6]
    bne TestMessage
    tst.l [Frame::TIME,a6]
    bne TestMessage
    or.w #$20,d5
    TestMessage:
    btst #4,d7
    beq StartKey
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    ble StartKey
    move.l [Frame::MESSAGE,a6],[a7]
    CallNear WaitForMessage
    or.w #$10,d5

    ; Nothing has happened yet, so the events are started.
    StartKey:
    tst.w d5
    bne.w TellIt
    btst #0,d7
    beq StartButton
    clr.l [a7]
    move.w #EventKind::KEY,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::KEY_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartButton:
    btst #1,d7
    beq StartPlace1
    move.l [Frame::BUTTONS,a6],[a7]
    move.w #EventKind::BUTTON,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::BUTTON_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartPlace1:
    btst #2,d7
    beq StartPlace2
    move.l a5,[a7]
    move.w #EventKind::PLACE,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::PLACE_1_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartPlace2:
    btst #3,d7
    beq StartMessage
    move.l [Frame::PLACE_2,a6],[a7]
    move.w #EventKind::PLACE,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::PLACE_2_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartMessage:
    btst #4,d7
    beq StartTime
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[Frame::REQUEST_PROCESS,a6]
    move.w #16,[Frame::REQUEST_BYTES,a6]
    move.l [Frame::MESSAGE,a6],[Frame::REQUEST_ADDRESS,a6]
    pea [Frame::REQUEST_PROCESS,a6]
    move.w #EventKind::READ,-[a7]
    CallGem StartEvent
    addq.l #6,a7
    move.w d0,[Frame::MESSAGE_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartTime:
    btst #5,d7
    beq Await
    move.w [TickLength],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::TIME,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    move.w #EventKind::TIME,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::TIMER_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    Await:
    move.w [Frame::STARTED,a6],[a7]
    CallGem AwaitEvents
    move.w d0,d6
    move.w [Frame::STARTED,a6],[a7]
    CallGem CancelEvents
    or.w d0,d6
    TellIt:
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    btst #1,d7
    bne TakeKey
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemButtons],[4,a0]

    ; The blocks' answers are taken.
    TakeKey:
    tst.w d5
    bne.w TestStep
    move.w d6,d0
    and.w [Frame::KEY_EVENT,a6],d0
    beq TakeButton
    move.w [Frame::KEY_EVENT,a6],[a7]
    CallGem TakeEvent
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[8,a0]
    or.w #1,d5
    TakeButton:
    move.w d6,d0
    and.w [Frame::BUTTON_EVENT,a6],d0
    beq TakePlace1
    move.w [Frame::BUTTON_EVENT,a6],[a7]
    CallGem TakeEvent
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[$A,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [AnsweredButtons],[4,a0]
    or.w #2,d5
    TakePlace1:
    move.w d6,d0
    and.w [Frame::PLACE_1_EVENT,a6],d0
    beq TakePlace2
    move.w [Frame::PLACE_1_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #4,d5
    TakePlace2:
    move.w d6,d0
    and.w [Frame::PLACE_2_EVENT,a6],d0
    beq TakeMessage
    move.w [Frame::PLACE_2_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #8,d5
    TakeMessage:
    move.w d6,d0
    and.w [Frame::MESSAGE_EVENT,a6],d0
    beq TakeTime
    move.w [Frame::MESSAGE_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #$10,d5
    TakeTime:
    move.w d6,d0
    and.w [Frame::TIMER_EVENT,a6],d0
    beq TestStep
    move.w [Frame::TIMER_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #$20,d5
    TestStep:
    btst #4,d5
    beq Return
    clr.w [StepIsSent]
    Return:
    move.w d5,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Sets how fast two clicks have to follow each other to count as a double click, or only tells it: the AES's
;; `evnt_dclick`.
;; In: a7 = the stack, with the return address, the speed, 0 to 4, and not 0 to set it, two words
;; Out: d0 = the speed, a word
;; Uses: d1-d2, a0-a2
.proc SetClickSpeed
    .enum Frame
        SPEED = 8
        SETS = $A
    .endenum
    link a6,#-4
    tst.w [Frame::SETS,a6]
    beq TellSpeed
    move.w [Frame::SPEED,a6],[ClickSpeed]
    movea.w [ClickSpeed],a0
    adda.l a0,a0
    movea.l #ClickTimes,a1
    move.w [0,a0,a1.l],d0
    ext.l d0
    divs [TickLength],d0
    move.w d0,[ClickTime]
    TellSpeed:
    move.w [ClickSpeed],d0
    ReturnGem 0
.endproc
