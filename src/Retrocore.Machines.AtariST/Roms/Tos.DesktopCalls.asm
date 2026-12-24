; retrocore: style=strict
;; TOS: THE DESKTOP'S CALLS OF THE AES
;;
;; The Desktop runs as a program for the AES, but as a part of the same ROM it calls the AES's routines directly, by way
;; of these. Nearly each passes its arguments on and then lets the other processes run, as a program's call through the
;; trap 2 does. They have the arguments of the C library's functions, unless something else is said. Tos.asm describes
;; the system as a whole.

.if TOS_VERSION < $206
;; Fills in the <GlobalArray> of the Desktop, as `appl_init` does for a program. Up to TOS 1.62 the two first words are
;; exchanged: the version gets 1, and the number of programs <GEM_VERSION>.
;; Out: d0 = 1
.proc StartDesktopGlobals
    lea [DesktopGlobals],a1
    .if TOS_VERSION >= $200
    move.l #DESKTOP_GEM_VERSION << 16 | 1,[a1]
    .else
    move.l #1 << 16 | GEM_VERSION,[a1]
    .endif
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[GlobalArray::ID,a1]
    move.w [ScreenPlaneCount],[GlobalArray::PLANES,a1]
    move.l #GemData,[GlobalArray::MEMORY,a1]
    move.w [IconDrives],[GlobalArray::ICON_DRIVES,a1]
    move.w [NoDrives],[GlobalArray::NO_DRIVES,a1]
    move.w [ProcessRecord::ID,a0],[DesktopId]
    moveq #1,d0
    rts
.endproc
.endif

;; Keeps the drives that have icons on the desktop. TOS 2.05 and 2.06 have no call of it.
;; In: a7 = the stack, with the return address and two words, for <IconDrives> and <NoDrives>
;; Out: d0 = 1
.proc KeepDriveBits
    move.w [4,a7],[IconDrives]
    move.w [6,a7],[NoDrives]
    moveq #1,d0
    rts
.endproc

.if TOS_VERSION < $206
;; Ends the Desktop as a program for the AES, as `appl_exit` does: takes the messages that are left out of its queue,
;; and waits until nobody draws.
;; Out: d0 = 1
.proc LeaveGem
    CallGem CloseAccessories

    ; The rest of the queue is read to a place that nobody uses.
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    beq DoLetOthersRun
    move.l #DiscardedMessages,-[a7]
    move.w [ProcessRecord::QUEUE_BYTES,a0],-[a7]
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #1,-[a7]
    CallGem PassMessage
    adda.w #10,a7
    DoLetOthersRun:
    CallGem LetOthersRun
    moveq #1,d0
    .if TOS_VERSION >= $200
    CallGem EndPauses
    .endif
    rts
.endproc
.endif

;; Sends a message to a program: `appl_write`.
;; In: a7 = the stack, with the return address, the program's number and the message's bytes, which are words, and its
;;   address
.proc SendMessageAndYield
    link a6,#0
    move.l [$C,a7],-[a7]
    move.l [$C,a7],-[a7]
    move.w #2,-[a7]
    CallGem PassMessage

    ; The end of many of the routines that follow: D0 is kept while the others run.
    TakeFrame:
    unlk a6
    LetOthersRun:
    move.l d0,-[a7]
    CallGem GiveWay
    move.l [a7]+,d0
    rts
.endproc

.if TOS_VERSION < $206
;; Calls the routine of an <OwnDrawing> with the address of its <DrawingRequest>.
;; In: a7 = the stack, with the return address, the routine's address, and that of the request
.proc CallWithRequest
    move.l [8,a7],-[a7]
    movea.l [8,a7],a0
    jsr [a0]
    addq.l #4,a7
    rts
.endproc
.endif

;; Waits for events: `evnt_multi`.
;; Out: d0 = the events, <GemEvent>
.proc WaitForEventsAndYield
    .enum Frame
        LOCALS = -$1A
        ANSWERED = -$14
        EVENTS = 8
        CLICKS = $A
        BUTTONS = $C
        STATE = $E
        PLACE_1 = $10
        PLACE_2 = $1A
        MESSAGE = $24
        TIME_LOW = $28
        TIME_HIGH = $2A
        ANSWERS = $2C
    .endenum
    link a6,#Frame::LOCALS

    ; The clicks, the buttons and the state go into one long, and the time into another.
    moveq #0,d0
    move.w [Frame::CLICKS,a6],d0
    swap d0
    moveq #0,d1
    move.w [Frame::BUTTONS,a6],d1
    lsl.w #8,d1
    add.w [Frame::STATE,a6],d1
    add.l d1,d0
    moveq #0,d1
    move.w [Frame::TIME_HIGH,a6],d1
    swap d1
    moveq #0,d2
    move.w [Frame::TIME_LOW,a6],d2
    add.l d2,d1
    pea [Frame::ANSWERED,a6]
    move.l [Frame::MESSAGE,a6],-[a7]
    move.l d0,-[a7]
    move.l d1,-[a7]
    pea [Frame::PLACE_2,a6]
    pea [Frame::PLACE_1,a6]
    move.w [Frame::EVENTS,a6],-[a7]
    CallGem WaitForEvents

    ; The answers go to the six addresses at the end of the arguments: the mouse's place, the buttons, the keys Shift,
    ; Control and Alternate, the key, and the number of the clicks.
    lea [Frame::ANSWERS,a6],a2
    lea [Frame::ANSWERED,a6],a1
    moveq #5,d1
    NextAnswer:
    movea.l [a2]+,a0
    move.w [a1]+,[a0]
    dbf d1,NextAnswer
    bra SendMessageAndYield::TakeFrame
.endproc

;; Waits for the mouse's button: `evnt_button`.
.proc WaitForButtonAndYield
    .enum Frame
        LOCALS = -8
        ANSWERED = -8
        CLICKS = 8
        BUTTONS = $A
        STATE = $C
        ANSWERS = $E
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::ANSWERED,a6]
    move.w [Frame::STATE,a6],-[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    CallGem WaitForButton
    lea [Frame::ANSWERS,a6],a2
    GiveFourAnswers:
    lea [Frame::ANSWERED,a6],a1
    GiveFour:
    moveq #3,d1
    bra WaitForEventsAndYield::NextAnswer
.endproc

;; Sets the time for a double click: `evnt_dclick`.
.proc SetClickSpeedAndYield
    move.l [4,a7],-[a7]
    CallGem SetClickSpeed
    addq.l #4,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Runs a dialog: `form_do`.
.proc RunDialogAndYield
    clr.w -[a7]
    CallGem ShowBusy
    move.w [$A,a7],[a7]
    move.l [6,a7],-[a7]
    CallGem RunDialog
    addq.l #6,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Prepares the screen for a dialog or ends it: `form_dial`.
.proc PrepareDialogAndYield
    pea [$E,a7]
    pea [$A,a7]
    move.w [$C,a7],-[a7]
    CallGem PrepareDialog
    lea [$A,a7],a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Shows an alert: `form_alert`.
.proc ShowAlertAndYield
    move.l [6,a7],-[a7]
    move.w [8,a7],-[a7]
    CallGem ShowAlert
    addq.l #6,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Shows an alert for a GEMDOS error: `form_error`.
.proc ShowGemdosErrorAndYield
    move.w [4,a7],-[a7]
    CallGem ShowGemdosError
    addq.l #2,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Puts a dialog into the middle of the screen: `form_center`.
.proc CenterDialogAndYield
    .enum Frame
        LOCALS = -8
        CENTER = -8
        TREE = 8
        ANSWERS = $C
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::CENTER,a6]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialog
    lea [Frame::ANSWERS,a6],a2
    lea [Frame::CENTER,a6],a1
    BranchOver bra, WaitForButtonAndYield::GiveFour
.endproc

.if TOS_VERSION < $206
;; Sets the mouse pointer's shape, or hides or shows it: `graf_mouse`.
.proc SetMouseShapeAndYield
    .enum Frame
        LOCALS = -4
        PICTURE = -4
        SHAPE = 8
        OWN_SHAPE = $A
    .endenum
    ; D7: the shape.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w [Frame::SHAPE,a6],d7
    cmp.w #OWN_POINTER,d7
    ble TestShape2
    cmp.w #HIDE_POINTER,d7
    bne TestShape
    CallGem HideMouse, HideMouse2
    TestShape:
    cmp.w #SHOW_POINTER,d7
    bne GiveOthersTurn
    CallGem ShowMouse
    GiveOthersTurn:
    bra DoGiveWay

    ; One of the AES's shapes. Their pictures start with the fourth of its resource's.
    TestShape2:
    cmp.w #OWN_POINTER,d7
    beq SetPicture
    move.l a6,[a7]
    subq.l #4,[a7]
    move.w d7,-[a7]
    addq.w #3,[a7]
    move.w #14,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::PICTURE,a6],a0
    move.l [a0],[Frame::PICTURE,a6]
    bra DoSetMouseShape
    SetPicture:
    move.l [Frame::OWN_SHAPE,a6],[Frame::PICTURE,a6]
    DoSetMouseShape:
    move.l [Frame::PICTURE,a6],[a7]
    CallGem SetMouseShape
    DoGiveWay:
    CallGem GiveWay
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc
.endif

;; Tells the VDI's handle and the measures of the text and the boxes: `graf_handle`. Nothing in the ROM calls it.
;; Out: d0 = the handle; the words at the four arguments' addresses = the width and the height of a character and of a
;;   box
.proc GetTextMeasures
    lea [4,a7],a1
    movea.l [a1]+,a0
    move.w [LetterWidth],[a0]
    movea.l [a1]+,a0
    move.w [LetterHeight],[a0]
    movea.l [a1]+,a0
    move.w [BoxWidth],[a0]
    movea.l [a1]+,a0
    move.w [BoxHeight],[a0]
    move.w [VdiHandle],d0
    rts
.endproc

;; Draws a box that follows the mouse: `graf_rubberbox`.
.proc DragRubberBoxAndYield
    lea [DragRubberBox],a0
    bra ReadMouseStateAndYield::PassFourLongs
.endproc

;; Tells where the mouse is and which buttons and keys are down: `graf_mkstate`.
.proc ReadMouseStateAndYield
    lea [ReadMouseState],a0

    ; The end of the routines that have up to 16 bytes of arguments: these are copied for the call.
    PassFourLongs:
    moveq #3,d0
    PassLong:
    move.l [$10,a7],-[a7]
    dbf d0,PassLong
    jsr [a0]
    adda.w #16,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Draws a box that grows: `graf_growbox`.
.proc GrowBoxAndYield
    lea [GrowBox],a0
    PassTwoRectangles:
    pea [$C,a7]
    pea [8,a7]
    jsr [a0]
    addq.w #8,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Draws a box that shrinks: `graf_shrinkbox`.
.proc ShrinkBoxAndYield
    lea [ShrinkBox],a0
    bra GrowBoxAndYield::PassTwoRectangles
.endproc

;; Shows a menu's title as selected or as normal: `menu_tnormal`, with 1 for normal.
.proc SetMenuTitleAndYield
    move.l #1 << 16 | 1,-[a7]
    moveq #1,d1
    tst.w [$E,a7]
    seq d0
    and.w d1,d0
    move.w d0,-[a7]
    move.w d1,-[a7]
    PassObject:
    move.w [$10,a7],-[a7]
    PassTree:
    move.l [$E,a7],-[a7]
    CallGem ChangeObjectState
    adda.w #14,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Shows a menu bar or takes it away: `menu_bar`.
.proc ShowMenuBarAndYield
    move.w [8,a7],-[a7]
    move.l [6,a7],-[a7]
    CallGem ShowMenuBar
    addq.w #6,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Sets or takes back the check mark before a menu's line: `menu_icheck`.
.proc CheckMenuItemAndYield
    clr.l -[a7]
    move.w [$E,a7],-[a7]
    move.w #ObjectState::CHECKED,-[a7]
    bra SetMenuTitleAndYield::PassObject
.endproc

;; Makes a menu's line one that can be chosen, or not: `menu_ienable`. When bit 15 of the object's number is set, the
;; line is drawn at once.
.proc EnableMenuItemAndYield
    moveq #1,d2
    clr.w -[a7]
    move.w [$A,a7],d0
    smi d0
    and.w d2,d0
    move.w d0,-[a7]
    tst.w [$E,a7]
    seq d0
    and.w d2,d0
    move.w d0,-[a7]
    move.w #ObjectState::DISABLED,-[a7]
    move.w [$10,a7],d0
    and.w #$7FFF,d0
    move.w d0,-[a7]
    bra SetMenuTitleAndYield::PassTree
.endproc

;; Tells an object's place on the screen: `objc_offset`.
.proc FindObjectPlaceAndYield
    lea [FindObjectPlace],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Moves an object among those with the same parent: `objc_order`.
.proc ReorderObjectAndYield
    lea [ReorderObject],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Finds the object at a place: `objc_find`.
.proc FindObjectAndYield
    lea [FindObject],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Adds an object to another one: `objc_add`.
.proc AddObjectAndYield
    lea [AddObject],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Draws the objects of a tree: `objc_draw`.
;; In: a7 = the stack, with the return address, the tree's address, the first object's number, how many levels to draw
;;   below it, and the rectangle to draw in, four words
.proc DrawObjectsAndYield
    pea [$C,a7]
    CallGem SetDrawingArea
    addq.w #4,a7
    lea [DrawObjects],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Changes an object's state and draws it: `objc_change`.
.proc ChangeObjectAndYield
    pea [$C,a7]
    CallGem SetDrawingArea
    move.l [$18,a7],-[a7]
    move.w [$10,a7],-[a7]
    move.l [$E,a7],-[a7]
    CallGem ChangeObject
    adda.w #14,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Gives back the memory of the Desktop's resource: `rsrc_free`. Nothing in the ROM calls it.
.proc FreeResourceAndYield
    pea [DesktopGlobals]
    CallGem FreeResource
    addq.w #4,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Tells the address of a part of the Desktop's resource: `rsrc_gaddr`.
.proc FindResourceAndYield
    move.l [8,a7],-[a7]
    move.l [8,a7],-[a7]
    pea [DesktopGlobals]
    CallGem FindResource
    adda.w #12,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Sets the program that runs next: `shel_write`.
.proc SetProgramToRunAndYield
    lea [SetProgramToRun],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Reads the text of DESKTOP.INF that the AES keeps: `shel_get`.
.proc GetDesktopTextAndYield
    lea [GetDesktopText],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Gives the text of DESKTOP.INF to the AES: `shel_put`.
.proc PutDesktopTextAndYield
    lea [PutDesktopText],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Takes a window from the screen: `wind_close`.
.proc CloseWindowAndYield
    lea [CloseWindow],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Gives a window's number back: `wind_delete`.
.proc DeleteWindowAndYield
    lea [DeleteWindow],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Tells which window is at a place: `wind_find`.
.proc FindWindowAtAndYield
    lea [FindWindowAt],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Keeps the screen or the mouse for the Desktop, or gives them free: `wind_update`.
.proc LockScreenAndYield
    lea [LockScreen],a0
    bra.w ReadMouseStateAndYield::PassFourLongs
.endproc

;; Gets a new window: `wind_create`.
.proc CreateWindowAndYield
    lea [CreateWindow],a0
    PassRectangle:
    pea [6,a7]
    move.w [8,a7],-[a7]
    jsr [a0]
    addq.w #6,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Shows a window: `wind_open`.
.proc OpenWindowAndYield
    lea [OpenWindow],a0
    bra CreateWindowAndYield::PassRectangle
.endproc

;; Reads something about a window: `wind_get`.
.proc GetWindowFieldAndYield
    .enum Frame
        LOCALS = -8
        ANSWERED = -8
        WINDOW = 8
        FIELD = $A
        ANSWERS = $C
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::ANSWERED,a6]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem GetWindowField
    lea [Frame::ANSWERS,a6],a2
    bra.w WaitForButtonAndYield::GiveFourAnswers
.endproc

;; Changes something about a window: `wind_set`.
.proc SetWindowFieldAndYield
    pea [8,a7]
    move.l [8,a7],-[a7]
    CallGem SetWindowField
    addq.l #8,a7
    bra.w SendMessageAndYield::LetOthersRun
.endproc

;; Works out a window's size from that of its inside, or the other way: `wind_calc`.
.proc FindWindowSizeAndYield
    moveq #6,d0
    PassLong:
    move.l [$1C,a7],-[a7]
    dbf d0,PassLong
    CallGem FindWindowSize
    .if TOS_VERSION >= $200
    adda.w #28,a7
    .else
    adda.l #$1C,a7
    .endif
    bra.w SendMessageAndYield::LetOthersRun
.endproc

.if TOS_VERSION >= $200
;; Calls the XBIOS for the Desktop, without a return address of its own in the way of the arguments. Nothing calls it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the XBIOS's answer
.proc AskDesktopXbios
    move.l [a7]+,[DesktopReturn]
    trap #14
    move.l [DesktopReturn],-[a7]
    rts
.endproc

;; Calls the BIOS for the Desktop, as <AskDesktopXbios> does.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the BIOS's answer
.proc AskDesktopBios
    move.l [a7]+,[DesktopReturn]
    trap #13
    move.l [DesktopReturn],-[a7]
    rts
.endproc

;; Calls GEMDOS for the Desktop, as <AskDesktopXbios> does.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
.proc AskDesktopGemdos
    move.l [a7]+,[DesktopReturn]
    trap #1
    move.l [DesktopReturn],-[a7]
    rts
.endproc
.endif
