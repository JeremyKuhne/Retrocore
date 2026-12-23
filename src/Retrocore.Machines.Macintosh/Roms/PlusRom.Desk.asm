; retrocore: style=strict
;; Macintosh Plus and SE ROMs: desk accessories, and what is made from resources ($415BE0-$41608D and $41021C-$4106E3)
;;
;; A desk accessory is a driver with a window, which it gets its events for from the system. Its number, less than 0, is
;; the window's <WindowRecord::KIND>, so that <GetAccessory> finds its driver.
;;
;; The second part gets patterns, pointers, texts, icons and pictures, and makes windows, controls and menus from
;; resources.
;;
;; *Inside Macintosh*, Volumes II and III (INSIDEMAC2, INSIDEMAC3), list the calls.

;; What a desk accessory is asked to do, as <IoParam::CONTROL_CODE>.
.enum AccessoryCall
    ;; Handle an event, whose address follows.
    ;; Also: accEvent (INSIDEMAC3)
    EVENT = 64
    ;; Do what it does from time to time.
    ;; Also: accRun (INSIDEMAC3)
    RUN = 65
    ;; Change the pointer's shape, if it has to.
    ;; Also: accCursor (INSIDEMAC3)
    POINTER = 66
    ;; Handle its menu: the menu's number and the item's follow, a word each.
    ;; Also: accMenu (INSIDEMAC3)
    MENU = 67
    ;; Undo, the first of the commands of the Edit menu.
    ;; Also: accUndo (INSIDEMAC3)
    EDIT = 68
.endenum

;; The frame of <CallAccessory>, from A6: an <IoParam> on the stack.
.enum AccessoryFrame
    LOCALS = -32
    ;; The request.
    REQUEST = -32
    ;; Its <IoParam::REFERENCE>, and what follows it.
    REFERENCE = -8
.endenum

;; How many bytes the requests on the stack have, each an <IoParam>.
.enum StackRequest
    ;; To make a volume known.
    VOLUME_BYTES = 24
    ;; To close a driver.
    CLOSE_BYTES = 30
    ;; To open one.
    OPEN_BYTES = 32
.endenum

;; Of <DeviceEntry::FLAGS>, set for a driver that is to be called from time to time.
;; Also: dNeedTime (INSIDEMAC3)
NEEDS_TIME_BIT = 5

;; What a program's window gives instead of a driver.
NOT_ACCESSORY = -1

;; A type of resource, 'PAT ': a pattern.
PATTERN_RESOURCE = 'P' << 24 | 'A' << 16 | 'T' << 8 | ' '

;; A type of resource, 'CURS': a pointer's shape.
CURSOR_RESOURCE = 'C' << 24 | 'U' << 16 | 'R' << 8 | 'S'

;; A type of resource, 'WIND': a <WindowTemplate>.
WINDOW_TEMPLATE_RESOURCE = 'W' << 24 | 'I' << 16 | 'N' << 8 | 'D'

;; A type of resource, 'MENU': a menu, as in a <MenuRecord>.
MENU_TEMPLATE_RESOURCE = 'M' << 24 | 'E' << 16 | 'N' << 8 | 'U'

;; A type of resource, 'MBAR': how many menus a menu bar has, a word, and their numbers, a word each.
MENU_BAR_RESOURCE = 'M' << 24 | 'B' << 16 | 'A' << 8 | 'R'

;; How many kinds of events <SystemEventRoutine> knows.
EVENT_KINDS = 12

;; What <GetNewWindow> makes a window from.
.enum WindowTemplate
    ;; The window's rectangle.
    BOUNDS = 0
    ;; Its kind, as for <NewWindow>: a word.
    KIND = 8
    ;; Whether to show it: a word whose high byte counts.
    VISIBLE = 10
    ;; Whether it has a close box: a word whose high byte counts.
    GOES_AWAY = 12
    ;; The long for <WindowRecord::REFERENCE>.
    REFERENCE = 14
    ;; Its title, a string.
    TITLE = 18
.endenum

;; What <GetNewControlRoutine> makes a control from.
.enum ControlTemplate
    ;; The control's rectangle.
    BOUNDS = 0
    ;; Its value: a word.
    VALUE = 8
    ;; Whether to show it: a word whose high byte counts.
    VISIBLE = 10
    ;; The largest value: a word.
    MAXIMUM = 12
    ;; The smallest value: a word.
    MINIMUM = 14
    ;; The number of its definition procedure times 16, and its variation: a word.
    KIND = 16
    ;; The long for <ControlRecord::REFERENCE>.
    REFERENCE = 18
    ;; Its title, a string.
    TITLE = 22
.endenum

;; The frame of <GetNewWindow>, from A6.
.enum GetWindowCall
    .if SE_ROM
    ;; A word that the ROM clears and doesn't use.
    LOCALS = -2
    .else
    LOCALS = 0
    .endif
    ;; The window that it goes behind, or -1 for in front.
    BEHIND = 8
    ;; Where to put its record, or 0 for a new block.
    RECORD = 12
    ;; The resource's number: a word.
    NUMBER = 16
    ;; The result: the window.
    RESULT = 18
.endenum

;; The frame of <GetNewControlRoutine>, from A6.
.enum GetControlCall
    LOCALS = 0
    ;; The window that it is in.
    WINDOW = 8
    ;; The resource's number: a word.
    NUMBER = 12
    ;; The result: the control's handle.
    RESULT = 14
.endenum

;; The frame of <GetRMenu> and <GetNewMBar>, from A6.
.enum GetMenuCall
    LOCALS = 0
    ;; The resource's number: a word.
    NUMBER = 8
    ;; The result: the menu's handle, or a menu bar's.
    RESULT = 10
.endenum

;; The flag of a call of the Device Manager that goes to the driver at once: <IMMEDIATE_BIT>.
IMMEDIATE = 1 << IMMEDIATE_BIT

;; Gives an event to the desk accessory that it is for: the SystemEvent trap. For a disk that was put in a drive, it
;; makes its volume known.
;; In: 4(a7) = the event (<EventRecord>)
;; Out: a7 = without the parameter, (a7) = whether a desk accessory took it, a Boolean in the high byte of a word that
;;   the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc SystemEventRoutine
    move.l a3,-[a7]
    movea.l [8,a7],a3
    clr.w [$000C,a7]

    ; The port that is in use, for the end.
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.w [a3],d0
    cmpi.w #EVENT_KINDS,d0
    bcc GiveNoEvent
    add.w d0,d0
    lea [EventRoutines,pc],a0
    adda.w [0,a0,d0.w],a0
    jmp [a0]
.endproc

;; Where each kind of event is handled, from this table.
EventRoutines:
    .dbyt GiveNoEvent - EventRoutines ; none
    .dbyt GiveNoEvent - EventRoutines ; the mouse's button pressed
    .dbyt GiveToFront - EventRoutines ; the button let go
    .dbyt GiveToFront - EventRoutines ; a key pressed
    .dbyt GiveToFront - EventRoutines ; a key let go
    .dbyt GiveToFront - EventRoutines ; a key held
    .dbyt GiveToWindow - EventRoutines ; a window to draw
    .if SE_ROM
    .dbyt DiskEvent - EventRoutines ; a disk
    .else
    .dbyt AddVolume - EventRoutines ; a disk
    .endif
    .dbyt GiveToWindow - EventRoutines ; a window that becomes active, or no longer is
    .dbyt GiveNoEvent - EventRoutines ; not used
    .dbyt GiveToFront - EventRoutines ; the network
    .dbyt GiveToFront - EventRoutines ; a driver's

;; Ends <SystemEventRoutine> with the answer that the event was taken.
EventTaken:
    addq.b #1,[4 + 4 + 4 + 4,a7]

;; Ends <SystemEventRoutine>.
GiveNoEvent:
    Trap SetPort
    movea.l [a7]+,a3
    move.l [a7]+,[a7]
    rts

;; An event for the window in front: its desk accessory gets it, if it wants events of this kind.
GiveToFront:
    subq.w #4,a7
    Trap FrontWindow
    movea.l [a7]+,a0
    bsr GetAccessory
    bne GiveNoEvent
    move.w [a3],d0
    move.w [DeviceEntry::EVENTS,a1],d1
    btst d0,d1
    beq GiveNoEvent
    bsr SendEvent
    bra EventTaken

;; Finds the driver of a desk accessory's window.
;; In: a0 = the window
;; Out: a0 = the driver's <DeviceEntry>'s handle, a1 = the <DeviceEntry>, d0 = 0, or <NOT_ACCESSORY> for a window that
;;   isn't one of a desk accessory, with A0 and A1 as they were, and the zero flag for it
;; Keeps: d1-d7, a2-a7
.proc GetAccessory
    move.w [WindowRecord::KIND,a0],d0
    bpl NotAccessory
    not.w d0
    asl.w #2,d0
    movea.l [UTableBase].w,a0
    movea.l [0,a0,d0.w],a0
    movea.l [a0],a1
    moveq #0,d0
    rts
    NotAccessory:
    moveq #NOT_ACCESSORY,d0
    rts
.endproc

;; Has a desk accessory handle an event.
;; In: a1 = its <DeviceEntry>, a3 = the event
.proc SendEvent
    moveq #AccessoryCall::EVENT,d0
.endproc

;; Has a desk accessory do something.
;; In: d0 = one of <AccessoryCall>, a word, a1 = its <DeviceEntry>, a3 = what goes with it, a long
;; Out: d0 = 0 or an error
;; Keeps: d3-d7, a2-a7
.proc CallAccessory
    link a6,#AccessoryFrame::LOCALS
    lea [AccessoryFrame::REFERENCE,a6],a0
    move.w [DeviceEntry::REFERENCE,a1],[a0]+
    move.w d0,[a0]+
    move.l a3,[a0]
    lea [AccessoryFrame::REQUEST,a6],a0
    Trap Control, IMMEDIATE
    unlk a6
    rts
.endproc

;; Has a desk accessory do what it does from time to time.
;; In: a1 = its <DeviceEntry>
.proc RunAccessory
    moveq #AccessoryCall::RUN,d0
    bra CallAccessory
.endproc

;; An event for the window that it names.
GiveToWindow:
    movea.l [EventRecord::MESSAGE,a3],a0
    bsr GetAccessory
    bne GiveNoEvent
    bsr SendEvent
    .if SE_ROM
    bra EventTaken

;; An event for a disk: one with an error in the message's high word is ejected, and another's volume is made known.
DiskEvent:
    tst.w [EventRecord::MESSAGE,a3]
    beq AddVolume
    movea.l [EjectDriveVector].w,a0
    move.w [EventRecord::MESSAGE + 2,a3],d1
    moveq #1,d2
    jsr [a0]
    .endif
    bra EventTaken

;; An event for a disk: makes the volume known. The error goes in the high word of the message, for the program.
AddVolume:
    suba.w #StackRequest::VOLUME_BYTES,a7
    movea.l a7,a0
    move.w [EventRecord::MESSAGE + 2,a3],[IoParam::VOLUME,a0]
    Trap MountVol
    adda.w #StackRequest::VOLUME_BYTES,a7
    move.w d0,[EventRecord::MESSAGE,a3]
    .if SE_ROM
    bra.w GiveNoEvent
    .else
    bra GiveNoEvent
    .endif

;; Handles a press of the mouse's button in a desk accessory's window: the SystemClick trap.
;; In: 4(a7) = the window, or 0 for none, 8(a7) = the event (<EventRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SystemClick
    ; The place of D0 is for the port that is in use.
    movem.l d0/d3-d4/a3-a4,-[a7]
    move.l a7,-[a7]
    Trap GetPort
    movea.l [$0018,a7],a4
    movea.l [WindowRecord::DEFINITION,a4],a3
    move.l [$001C,a7],d4
    move.l a4,d0
    beq.w InDesk
    movea.l a4,a0
    .if SE_ROM
    bsr.w GetAccessory
    .else
    bsr GetAccessory
    .endif
    bne Done

    ; Asks the window's definition procedure where in the window it is.
    move.l a1,d3
    moveq #0,d0
    move.b [WindowRecord::DEFINITION,a4],d0
    clr.l -[a7]
    move.w d0,-[a7]
    move.l a4,-[a7]
    move.w #WindowMessage::HIT,-[a7]
    movea.l d4,a0
    move.l [EventRecord::MOUSE,a0],-[a7]
    move.l a3,-[a7]
    Trap LoadResource
    movea.l [a3],a0
    bset #LOCKED_BIT,[a3]
    jsr [a0]
    bclr #LOCKED_BIT,[a3]
    move.l [a7]+,d0
    beq Done
    subq.w #WindowHit::DRAG,d0
    beq Drag
    subq.w #WindowHit::CLOSE_BOX - WindowHit::DRAG,d0
    beq InCloseBox

    ; Elsewhere in the window in front, the click is an event for the desk accessory.
    clr.l -[a7]
    Trap FrontWindow
    move.l [a7]+,d0
    cmp.l a4,d0
    bne NotInFront
    movea.l d4,a3
    movea.l d3,a1
    bsr.w SendEvent
    Done:
    Trap SetPort
    movem.l [a7]+,d3-d4/a3-a4
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]

    ; Without a window, the program's routine for the desk gets it.
    InDesk:
    tst.l [DeskHook].w
    beq Done
    move.l [WMgrPort].w,-[a7]
    Trap SetPort
    move.l [GrayRgn].w,-[a7]
    Trap SetClip
    clr.l -[a7]
    Trap ClipAbove
    movea.l d4,a0
    movea.l [DeskHook].w,a1
    moveq #-1,d0
    jsr [a1]
    bra Done
    NotInFront:
    move.l a4,-[a7]
    Trap SelectWindow
    bra Done
    Drag:
    move.l a4,-[a7]
    movea.l d4,a0
    move.l [EventRecord::MOUSE,a0],-[a7]
    movea.l [a5],a0
    pea [QuickDrawGlobals::SCREEN + BitMap::BOUNDS,a0]
    Trap DragWindow
    bra Done
    InCloseBox:
    clr.w -[a7]
    move.l a4,-[a7]
    movea.l d4,a0
    move.l [EventRecord::MOUSE,a0],-[a7]
    Trap TrackGoAway
    tst.b [a7]+
    beq Done
    movea.l d3,a1
    move.l [AccessoryCloseHook].w,d0
    bne CallHook
    move.w [DeviceEntry::REFERENCE,a1],-[a7]
    Trap CloseDeskAcc
    bra Done

    ; The program closes it in its own way.
    CallHook:
    movea.l d0,a0
    jsr [a0]
    bra Done
.endproc

;; Gives the desk accessories and other drivers their time: the SystemTask trap.
;; In: InSystemTask = its highest bit is set while this runs already
;; Keeps: d3-d7, a2-a7
.proc SystemTaskRoutine
    movem.l d3/a3,-[a7]
    bset #7,[InSystemTask].w
    bne.w Done
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort

    ; The one in front may change the pointer.
    clr.l -[a7]
    Trap FrontWindow
    move.l [a7]+,d0
    beq RunAll
    movea.l d0,a0
    bsr.w GetAccessory
    bne RunAll
    btst #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    bne RunAll
    moveq #AccessoryCall::POINTER,d0
    bsr.w CallAccessory

    ; All open drivers that need time, and aren't at work, get it when their delay is over.
    RunAll:
    movea.l [UTableBase].w,a3
    move.w [UnitCount].w,d3
    NextUnit:
    move.l [a3]+,d0
    beq UnitDone
    movea.l d0,a0
    movea.l [a0],a1
    move.w [DeviceEntry::FLAGS,a1],d0
    andi.w #1 << (8 + NEEDS_TIME_BIT) | 1 << ACTIVE_BIT | 1 << OPENED_BIT,d0
    cmpi.w #1 << (8 + NEEDS_TIME_BIT) | 1 << OPENED_BIT,d0
    bne UnitDone
    moveq #0,d0
    move.w [DeviceEntry::DELAY,a1],d0
    beq RunIt
    add.l [DeviceEntry::TICKS,a1],d0
    cmp.l [Ticks].w,d0
    bgt UnitDone
    move.l [Ticks].w,[DeviceEntry::TICKS,a1]
    RunIt:
    bsr.w RunAccessory
    UnitDone:
    subq.w #1,d3
    bgt NextUnit
    Trap SetPort
    clr.b [InSystemTask].w
    Done:
    movem.l [a7]+,d3/a3
    rts
.endproc

;; Has a desk accessory handle a choice from its menu: the SystemMenu trap.
;; In: 4(a7) = the menu's number, a word, 6(a7) = the item's number, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SystemMenuRoutine
    movem.l a2-a3,-[a7]
    move.l [$000C,a7],d1
    swap d1

    ; If all of the menu bar is a desk accessory's, that one's number counts.
    move.w [MBarEnable].w,d0
    beq NumberKnown
    move.w d0,d1
    NumberKnown:
    movea.l [UTableBase].w,a2
    move.w [UnitCount].w,d2
    NextUnit:
    move.l [a2]+,d0
    beq UnitDone
    movea.l d0,a0
    movea.l [a0],a1
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq UnitDone
    cmp.w [DeviceEntry::MENU,a1],d1
    bne UnitDone
    movea.l [$000C,a7],a3
    moveq #AccessoryCall::MENU,d0
    bsr.w CallAccessory
    bra Done
    UnitDone:
    subq.w #1,d2
    bgt NextUnit
    Done:
    movem.l [a7]+,a2-a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Has the desk accessory in front do a command of the Edit menu: the SysEdit trap.
;; In: 4(a7) = the command, from 0 for Undo, a word
;; Out: a7 = without the parameter, (a7) = whether there was one, a Boolean in the high byte of a word that the caller
;;   has made room for
;; Keeps: d3-d7, a2-a6
.proc SysEdit
    clr.w [6,a7]

    ; Room for the port, and over it for the window.
    subq.w #4 + 4,a7
    pea [4,a7]
    Trap GetPort
    Trap FrontWindow
    move.l [a7]+,d0
    beq Done
    movea.l d0,a0
    bsr.w GetAccessory
    bne Done
    move.w [8,a7],d0
    addi.w #AccessoryCall::EDIT,d0
    bsr.w CallAccessory
    addq.b #1,[$000A,a7]
    Done:
    Trap SetPort
    bra CloseDeskAccRoutine::DropWord
.endproc

;; Opens a desk accessory, and brings its window to the front: the OpenDeskAcc trap.
;; In: 4(a7) = its name, a string
;; Out: a7 = without the parameter, (a7) = its number (<IoParam::REFERENCE>), or 0 if it can't be opened, a word that
;;   the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc OpenDeskAcc
    clr.w [8,a7]
    suba.w #StackRequest::OPEN_BYTES,a7
    move.l [StackRequest::OPEN_BYTES + 4,a7],[IoParam::NAME,a7]
    clr.w [IoParam::VOLUME,a7]
    move.w #OPEN_ACCESSORY,[IoParam::FILE_VERSION,a7]
    clr.l [IoParam::MISCELLANEOUS,a7]
    movea.l a7,a0
    Trap Open
    bne Done
    move.w [IoParam::REFERENCE,a7],d0
    move.w d0,[StackRequest::OPEN_BYTES + 4 + 4,a7]
    not.w d0
    asl.w #2,d0
    movea.l [UTableBase].w,a1
    movea.l [0,a1,d0.w],a1
    movea.l [a1],a1
    move.l [DeviceEntry::WINDOW,a1],d0
    beq Done
    move.l d0,-[a7]
    move.l d0,-[a7]
    Trap SelectWindow
    Trap ShowWindow
    Done:
    adda.w #StackRequest::OPEN_BYTES,a7
    move.l [a7]+,[a7]
    rts
.endproc

;; Closes a desk accessory: the CloseDeskAcc trap.
;; In: 4(a7) = its number (<IoParam::REFERENCE>), a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CloseDeskAccRoutine
    move.w [4,a7],d0
    suba.w #StackRequest::CLOSE_BYTES,a7
    move.w d0,[IoParam::REFERENCE,a7]
    movea.l a7,a0
    Trap Close
    adda.w #StackRequest::CLOSE_BYTES,a7

    ;; Takes a word parameter off the stack, and returns.
    DropWord:
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Gets a pattern: the GetPattern trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetPatternRoutine
    move.l #PATTERN_RESOURCE,d0

    ;; Gets a resource by the number in the parameter.
    ;; In: d0 = its type
    GetIt:
    subq.w #4,a7
    move.l d0,-[a7]
    move.w [$000C,a7],-[a7]
    Trap GetResource
    move.l [a7]+,d0
    movea.l [a7]+,a0
    addq.w #2,a7
    move.l d0,[a7]
    jmp [a0]
.endproc

;; Gets a pointer's shape: the GetCursor trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetCursor
    move.l #CURSOR_RESOURCE,d0
    bra GetPatternRoutine::GetIt
.endproc

;; Gets a string: the GetString trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetString
    move.l #STRING_RESOURCE,d0
    bra GetPatternRoutine::GetIt
.endproc

;; Gets an icon: the GetIcon trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetIconRoutine
    move.l #ICON_RESOURCE,d0
    bra GetPatternRoutine::GetIt
.endproc

;; Gets a picture: the GetPicture trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetPicture
    move.l #PICTURE_RESOURCE,d0
    bra GetPatternRoutine::GetIt
.endproc

;; Makes a window from a resource: the GetNewWindow trap.
;; In: 4(a7) = the window that it goes behind, or -1 for in front, 8(a7) = where to put its <WindowRecord>, or 0 for a
;;   new block, 12(a7) = the number of the <WINDOW_TEMPLATE_RESOURCE>, a word
;; Out: a7 = without the parameters, (a7) = the window, or 0 if there is no such resource, a long that the caller has
;;   made room for
;; Keeps: d3-d7, a2-a6
.proc GetNewWindow
    link a6,#GetWindowCall::LOCALS
    .if SE_ROM
    clr.w [GetWindowCall::LOCALS,a6]
    .endif
    move.l a3,-[a7]
    clr.l [GetWindowCall::RESULT,a6]
    subq.w #4,a7
    move.l #WINDOW_TEMPLATE_RESOURCE,-[a7]
    move.w [GetWindowCall::NUMBER,a6],-[a7]
    Trap GetResource
    movea.l [a7]+,a3
    move.l a3,d0
    beq Done
    movea.l [a3],a0
    subq.w #4,a7
    move.l [GetWindowCall::RECORD,a6],-[a7]
    move.l a0,-[a7]
    pea [WindowTemplate::TITLE,a0]

    ; Whether it is visible, and its kind, together.
    move.l [WindowTemplate::KIND,a0],-[a7]
    move.l [GetWindowCall::BEHIND,a6],-[a7]
    move.w [WindowTemplate::GOES_AWAY,a0],-[a7]
    move.l [WindowTemplate::REFERENCE,a0],-[a7]
    .if SE_ROM
    movea.l a3,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a3]
    .endif
    Trap NewWindow
    move.l [a7]+,[GetWindowCall::RESULT,a6]
    move.l a3,-[a7]
    Trap ReleaseResource
    Done:
    movea.l [a7]+,a3
    unlk a6
    movea.l [a7]+,a0
    adda.w #4 + 4 + 2,a7
    jmp [a0]
.endproc

;; Makes a control from a resource: the GetNewControl trap.
;; In: 4(a7) = the window, 8(a7) = the number of the <CONTROL_TEMPLATE_RESOURCE>, a word
;; Out: a7 = without the parameters, (a7) = the control's handle, or 0 if there is no such resource, a long that the
;;   caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetNewControlRoutine
    link a6,#0
    move.l a3,-[a7]
    clr.l [GetControlCall::RESULT,a6]
    subq.w #4,a7
    move.l #CONTROL_TEMPLATE_RESOURCE,-[a7]
    move.w [GetControlCall::NUMBER,a6],-[a7]
    Trap GetResource
    movea.l [a7]+,a3
    move.l a3,d0
    beq Done
    movea.l [a3],a0
    subq.w #4,a7
    move.l [GetControlCall::WINDOW,a6],-[a7]
    move.l a0,-[a7]
    pea [ControlTemplate::TITLE,a0]
    lea [ControlTemplate::VALUE,a0],a1

    ; Its value and whether it is visible, its largest and smallest value, its kind, and its reference value.
    move.l [a1]+,-[a7]
    move.l [a1]+,-[a7]
    move.w [a1]+,-[a7]
    move.l [a1]+,-[a7]
    .if SE_ROM
    movea.l a3,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a3]
    .endif
    Trap NewControl
    move.l [a7]+,[GetControlCall::RESULT,a6]
    move.l a3,-[a7]
    Trap ReleaseResource
    Done:
    movea.l [a7]+,a3
    unlk a6
    movea.l [a7]+,a0
    addq.w #4 + 2,a7
    jmp [a0]
.endproc

;; Gets a menu from a resource, with its definition procedure: the GetRMenu trap.
;; In: 4(a7) = the number of the <MENU_TEMPLATE_RESOURCE>, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is no such resource, a long that the caller has
;;   made room for
;; Keeps: d3-d7, a2-a6
.proc GetRMenu
    link a6,#0
    move.l a3,-[a7]

    ; <ResLoad> is put back at the end.
    move.w [ResLoad].w,-[a7]
    moveq #0,d0
    bsr GetMenuResource
    beq Done
    move.l [a3],d0
    beq LoadIt

    ; It is in memory. If its definition procedure is a handle already, there is nothing more to do.
    clr.l -[a7]
    movea.l [a3],a0
    move.l [MenuRecord::DEFINITION,a0],-[a7]
    clr.l -[a7]
    pea [4 + 4,a7]
    clr.l -[a7]
    Trap GetResInfo
    move.l [a7]+,d0
    cmpi.l #MENU_RESOURCE,d0
    beq Done
    bra GetProcedure
    LoadIt:
    moveq #1,d0
    bsr GetMenuResource
    beq Done

    ; The handle takes the place of the procedure's number.
    GetProcedure:
    subq.w #4,a7
    move.l #MENU_RESOURCE,-[a7]
    movea.l [a3],a0
    move.w [MenuRecord::DEFINITION,a0],-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    movea.l [a3],a0
    move.l [a7]+,[MenuRecord::DEFINITION,a0]
    move.l a3,-[a7]
    Trap CalcMenuSize
    Done:
    Trap SetResLoad
    movea.l [a7]+,a3
    unlk a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]

    ;; Gets the menu's resource.
    ;; In: d0 = whether to load it, a Boolean in the low byte, a6 = <GetMenuCall>'s frame
    ;; Out: a3 = its handle, GetMenuCall::RESULT = the same, zero = set if there is none
    GetMenuResource:
    move.b d0,-[a7]
    Trap SetResLoad
    subq.w #4,a7
    move.l #MENU_TEMPLATE_RESOURCE,-[a7]
    move.w [GetMenuCall::NUMBER,a6],-[a7]
    Trap GetResource
    movea.l [a7]+,a3
    move.l a3,[GetMenuCall::RESULT,a6]
    rts
.endproc

;; Makes a menu bar from resources, but leaves the one that is in use: the GetNewMBar trap.
;; In: 4(a7) = the number of the <MENU_BAR_RESOURCE>, a word
;; Out: a7 = without the parameter, (a7) = the menu bar's handle, or 0 if there is no such resource, a long that the
;;   caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetNewMBar
    link a6,#0
    movem.l d3/a3,-[a7]
    clr.l [GetMenuCall::RESULT,a6]

    ; Keeps a copy of the menu bar that is in use, on the stack.
    subq.w #4,a7
    Trap GetMenuBar
    Trap ClearMenuBar
    subq.w #4,a7
    move.l #MENU_BAR_RESOURCE,-[a7]
    move.w [GetMenuCall::NUMBER,a6],-[a7]
    Trap GetResource
    movea.l [a7]+,a3
    move.l a3,d0
    beq PutBack
    moveq #0,d3
    NextMenu:
    subq.w #4,a7
    movea.l [a3],a0
    move.w d3,d0
    add.w d0,d0
    move.w [2,a0,d0.w],-[a7]
    .if SE_ROM
    Trap GetRMenu
    .else
    bsr.w GetRMenu
    .endif
    clr.w -[a7]
    Trap InsertMenu
    movea.l [a3],a0
    addq.w #1,d3
    cmp.w [a0],d3
    blt NextMenu
    subq.w #4,a7
    Trap GetMenuBar
    move.l [a7]+,[GetMenuCall::RESULT,a6]
    move.l a3,-[a7]
    Trap ReleaseResource
    PutBack:
    move.l [a7],-[a7]
    Trap SetMenuBar
    movea.l [a7]+,a0
    Trap DisposHandle
    movem.l [a7]+,d3/a3
    unlk a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc
