; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP'S CALLS OF THE AES
;;
;; The Desktop calls the AES's functions through these routines, nearly all of which then let the other processes run.
;; Tos.DesktopCalls.asm has the later versions'. Tos.asm describes the system as a whole.

;; Fills in the <GlobalArray> of the Desktop, as `appl_init` does for a program. From TOS 1.02 up to 1.62 the two first
;; words are exchanged: the version gets 1, and the number of programs <AES_VERSION>. TOS 1.00 gives the version, and
;; only the low word of the memory's address. A fault there: all but the version go twice as far from the start as their
;; places are, some of them behind the array.
;; Out: d0 = 1
.proc StartDesktopGlobals
    .if TOS_VERSION < $102
    link a6,#-4
    move.w #AES_VERSION,[DesktopGlobals + GlobalArray::VERSION]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[DesktopGlobals + 2 * GlobalArray::ID]
    move.w [ScreenPlaneCount],[DesktopGlobals + 2 * GlobalArray::PLANES]
    move.l #GemData,d0
    move.w d0,[DesktopGlobals + 2 * GlobalArray::MEMORY]
    move.w [IconDrives],[DesktopGlobals + 2 * GlobalArray::ICON_DRIVES]
    move.w [NoDrives],[DesktopGlobals + 2 * GlobalArray::NO_DRIVES]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[DesktopId]
    moveq #1,d0
    ReturnGem 0
    .else
    link a6,#0
    movem.l d6-d7,-[a7]
    move.l #DesktopGlobals,d7
    movea.l d7,a0
    move.l #1 << 16 | AES_VERSION,[a0]
    movea.l d7,a0
    addq.l #GlobalArray::ID,a0
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::PLANES,a0
    move.w [ScreenPlaneCount],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::MEMORY,a0
    move.l #GemData,[a0]
    movea.l d7,a0
    adda.l #GlobalArray::ICON_DRIVES,a0
    move.w [IconDrives],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::NO_DRIVES,a0
    move.w [NoDrives],[a0]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[DesktopId]
    moveq #1,d0
    ReturnGem SAVED_D7
    .endif
.endproc

;; Keeps the drives that have icons on the desktop.
;; In: a7 = the stack, with the return address and two words, for <IconDrives> and <NoDrives>
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc KeepDriveBits
    .enum Frame
        ICON_DRIVES = 8
        NO_DRIVES = $A
    .endenum
    link a6,#-4
    move.w [Frame::ICON_DRIVES,a6],[IconDrives]
    move.w [Frame::NO_DRIVES,a6],[NoDrives]
    moveq #1,d0
    ReturnGem 0
.endproc

;; Ends the Desktop as a program for the AES, as `appl_exit` does: takes the messages that are left out of its queue,
;; and waits until nobody draws.
;; Out: d0 = 1
.proc LeaveGem
    link a6,#-4
    CallGem CloseAccessories
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    beq IsEmpty

    ; The rest of the queue is read to a place that nobody uses.
    move.l #DiscardedMessages,[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::QUEUE_BYTES,a0],-[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #1,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    IsEmpty:
    CallGem LetOthersRun
    moveq #1,d0
    ReturnGem 0
.endproc

;; Sends a message to a program: `appl_write`.
;; In: a7 = the stack, with the return address, the program's number and the message's bytes, which are words, and its
;;   address
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc SendMessageAndYield
    .enum Frame
        RESULT = -2
        PROGRAM = 8
        BYTES = $A
        MESSAGE = $C
    .endenum
    link a6,#-6
    move.l [Frame::MESSAGE,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::BYTES,a6],-[a7]
    move.w [Frame::PROGRAM,a6],-[a7]
    .else
    move.l [Frame::PROGRAM,a6],-[a7]
    .endif
    move.w #2,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Calls the routine of an <OwnDrawing> with the address of its <DrawingRequest>.
;; In: a7 = the stack, with the return address, the routine's address, and that of the request
;; Uses: d0-d2, a0-a2
.proc CallWithRequest
    .enum Frame
        ROUTINE = 8
        REQUEST = $C
    .endenum
    link a6,#-4
    move.l [Frame::REQUEST,a6],-[a7]
    movea.l [Frame::ROUTINE,a6],a0
    jsr [a0]
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Waits for events: `evnt_multi`.
;; In: a7 = the stack, with the return address, what to wait for, <GemEvent>, how many clicks, the buttons, their state,
;;   four words, for each of two rectangles a word that is 1 to wait for the mouse to leave it, and its four words, the
;;   address for a message, the time, two words, the low one first, and the addresses for the mouse's place, its
;;   buttons, the keys as `Kbshift` tells them, the key and the number of the clicks, words
;; Out: d0 = the events, <GemEvent>
;; Uses: d1-d2, a0-a2
.proc WaitForEventsAndYield
    .enum Frame
        LOCALS = -$1A
        RESULT = -$16
        NOW = -$14
        TIME = -8
        WANTED_CLICKS = -4
        EVENTS = 8
        CLICKS = $A
        BUTTONS = $C
        STATE = $E
        PLACE_1 = $10
        PLACE_2 = $1A
        MESSAGE = $24
        TIME_LOW = $28
        TIME_HIGH = $2A
        MOUSE_X = $2C
        MOUSE_Y = $30
        BUTTONS_NOW = $34
        KEYS = $38
        KEY = $3C
        CLICKS_NOW = $40
    .endenum
    link a6,#Frame::LOCALS

    ; The clicks, the buttons and the state go into one long, and the time into another.
    clr.l d0
    move.w [Frame::CLICKS,a6],d0
    moveq #16,d1
    asl.l d1,d0
    move.l d0,[Frame::WANTED_CLICKS,a6]
    move.w [Frame::BUTTONS,a6],d0
    lsl.w #8,d0
    add.w [Frame::STATE,a6],d0
    swap d0
    clr.w d0
    swap d0
    add.l d0,[Frame::WANTED_CLICKS,a6]
    clr.l d0
    move.w [Frame::TIME_HIGH,a6],d0
    moveq #16,d1
    asl.l d1,d0
    move.l d0,[Frame::TIME,a6]
    clr.l d0
    move.w [Frame::TIME_LOW,a6],d0
    add.l d0,[Frame::TIME,a6]
    move.l a6,[a7]
    addi.l #Frame::NOW,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    move.l [Frame::WANTED_CLICKS,a6],-[a7]
    move.l [Frame::TIME,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE_2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE_1,[a7]
    move.w [Frame::EVENTS,a6],-[a7]
    CallGem WaitForEvents
    adda.l #22,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    movea.l [Frame::MOUSE_X,a6],a0
    move.w [Frame::NOW,a6],[a0]
    movea.l [Frame::MOUSE_Y,a6],a0
    move.w [Frame::NOW + 2,a6],[a0]
    movea.l [Frame::BUTTONS_NOW,a6],a0
    move.w [Frame::NOW + 4,a6],[a0]
    movea.l [Frame::KEYS,a6],a0
    move.w [Frame::NOW + 6,a6],[a0]
    movea.l [Frame::KEY,a6],a0
    move.w [Frame::NOW + 8,a6],[a0]
    movea.l [Frame::CLICKS_NOW,a6],a0
    move.w [Frame::NOW + 10,a6],[a0]
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Waits for the mouse's button: `evnt_button`.
;; In: a7 = the stack, with the return address, how many clicks to wait for, the buttons, their state, three words,
;;   and the addresses for the mouse's place, its buttons and the keys as `Kbshift` tells them, words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc WaitForButtonAndYield
    .enum Frame
        RESULT = -$A
        NOW = -8
        CLICKS = 8
        BUTTONS = $A
        STATE = $C
        X = $E
        Y = $12
        STATE_NOW = $16
        KEYS = $1A
    .endenum
    link a6,#-$E
    move.l a6,[a7]
    subq.l #-Frame::NOW,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::STATE,a6],-[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    .else
    move.l [Frame::BUTTONS,a6],-[a7]
    .endif
    move.w [Frame::CLICKS,a6],-[a7]
    CallGem WaitForButton
    addq.l #6,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    movea.l [Frame::X,a6],a0
    move.w [Frame::NOW,a6],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [Frame::NOW + 2,a6],[a0]
    movea.l [Frame::STATE_NOW,a6],a0
    move.w [Frame::NOW + 4,a6],[a0]
    movea.l [Frame::KEYS,a6],a0
    move.w [Frame::NOW + 6,a6],[a0]
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Sets the time for a double click: `evnt_dclick`.
;; In: a7 = the stack, with the return address, the speed, 0 for the slowest to 4, and 1 to set it or 0 only to read
;;   it
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc SetClickSpeedAndYield
    .enum Frame
        RESULT = -2
        SPEED = 8
        SETS = $A
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    move.w [Frame::SETS,a6],[a7]
    move.w [Frame::SPEED,a6],-[a7]
    .else
    move.l [Frame::SPEED,a6],-[a7]
    .endif
    CallGem SetClickSpeed
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Runs a dialog: `form_do`.
;; In: a7 = the stack, with the return address, the tree, and the first field to type into, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc RunDialogAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        FIELD = $C
    .endenum
    link a6,#-6
    .if TOS_VERSION >= $102
    clr.w [a7]
    CallGem ShowBusy
    .endif
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialog
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Prepares the screen for a dialog or ends it: `form_dial`.
;; In: a7 = the stack, with the return address, what to do, a word, and two rectangles, a small one and that of the
;;   dialog
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc PrepareDialogAndYield
    .enum Frame
        RESULT = -2
        WORK = 8
        SMALL_AREA = $A
        AREA = $12
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SMALL_AREA,[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallGem PrepareDialog
    addq.l #6,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Shows an alert: `form_alert`.
;; In: a7 = the stack, with the return address, the button for `Return`, a word, and the address of the text
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ShowAlertAndYield
    .enum Frame
        RESULT = -2
        BUTTON = 8
        TEXT = $A
    .endenum
    link a6,#-6
    move.l [Frame::TEXT,a6],[a7]
    move.w [Frame::BUTTON,a6],-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Shows an alert for a GEMDOS error: `form_error`.
;; In: a7 = the stack, with the return address, the error's number as PC-DOS has it, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ShowGemdosErrorAndYield
    .enum Frame
        RESULT = -2
        ERROR = 8
    .endenum
    link a6,#-6
    move.w [Frame::ERROR,a6],[a7]
    CallGem ShowGemdosError
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Puts a dialog into the middle of the screen: `form_center`.
;; In: a7 = the stack, with the return address, the tree, and four addresses for its rectangle, words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc CenterDialogAndYield
    .enum Frame
        AREA = -$A
        RESULT = -2
        TREE = 8
        X = $C
        Y = $10
        WIDTH = $14
        HEIGHT = $18
    .endenum
    link a6,#-$E
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    movea.l [Frame::X,a6],a0
    move.w [Frame::AREA,a6],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [Frame::AREA + 2,a6],[a0]
    movea.l [Frame::WIDTH,a6],a0
    move.w [Frame::AREA + 4,a6],[a0]
    movea.l [Frame::HEIGHT,a6],a0
    move.w [Frame::AREA + 6,a6],[a0]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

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
    ble IsPicture
    cmp.w #HIDE_POINTER,d7
    bne TestIfShow
    CallGem HideMouse, HideMouse2
    TestIfShow:
    cmp.w #SHOW_POINTER,d7
    bne ShapeDone
    CallGem ShowMouse
    ShapeDone:
    bra LetOthersGo

    ; One of the AES's shapes. Their pictures start with the fourth of its resource's.
    IsPicture:
    cmp.w #OWN_POINTER,d7
    beq UseOwnShape
    move.l a6,[a7]
    subq.l #-Frame::PICTURE,[a7]
    move.w d7,-[a7]
    addq.w #3,[a7]
    move.w #14,-[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    movea.l [Frame::PICTURE,a6],a0
    move.l [a0],[Frame::PICTURE,a6]
    bra ShowPicture
    UseOwnShape:
    move.l [Frame::OWN_SHAPE,a6],[Frame::PICTURE,a6]
    ShowPicture:
    move.l [Frame::PICTURE,a6],[a7]
    CallGem SetMouseShape
    LetOthersGo:
    CallGem GiveWay
    ReturnGem SAVED_D7
.endproc

;; Tells the VDI's handle and the measures of the text and the boxes: `graf_handle`. Nothing in the ROM calls it.
;; In: a7 = the stack, with the return address, four addresses for words
;; Out: d0 = the handle; the words at the four arguments' addresses = the width and the height of a character and of a
;;   box
;; Uses: d1-d2, a0-a2
.proc GetTextMeasures
    .enum Frame
        LETTER_WIDTH = 8
        LETTER_HEIGHT = $C
        BOX_WIDTH = $10
        BOX_HEIGHT = $14
    .endenum
    link a6,#-4
    movea.l [Frame::LETTER_WIDTH,a6],a0
    move.w [LetterWidth],[a0]
    movea.l [Frame::LETTER_HEIGHT,a6],a0
    move.w [LetterHeight],[a0]
    movea.l [Frame::BOX_WIDTH,a6],a0
    move.w [BoxWidth],[a0]
    movea.l [Frame::BOX_HEIGHT,a6],a0
    move.w [BoxHeight],[a0]
    move.w [VdiHandle],d0
    ReturnGem 0
.endproc

;; Draws a box that follows the mouse: `graf_rubberbox`.
;; In: a7 = the stack, with the return address, the place of the corner, the least width and height, four words, and
;;   the addresses for the width and the height
;; Uses: d0-d2, a0-a2
.proc DragRubberBoxAndYield
    .enum Frame
        X = 8
        Y = $A
        LEAST_WIDTH = $C
        LEAST_HEIGHT = $E
        WIDTH = $10
        HEIGHT = $14
    .endenum
    link a6,#-4
    move.l [Frame::HEIGHT,a6],[a7]
    move.l [Frame::WIDTH,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::LEAST_HEIGHT,a6],-[a7]
    move.w [Frame::LEAST_WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::LEAST_WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    .endif
    CallGem DragRubberBox
    adda.l #12,a7
    CallGem GiveWay
    ReturnGem 0
.endproc

;; Tells where the mouse is and which buttons and keys are down: `graf_mkstate`.
;; In: a7 = the stack, with the return address, the addresses for the mouse's place, its buttons and the keys as
;;   `Kbshift` tells them, words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ReadMouseStateAndYield
    .enum Frame
        RESULT = -2
        MOUSE_X = 8
        MOUSE_Y = $C
        BUTTONS = $10
        KEYS = $14
    .endenum
    link a6,#-6
    move.l [Frame::KEYS,a6],[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l [Frame::MOUSE_Y,a6],-[a7]
    move.l [Frame::MOUSE_X,a6],-[a7]
    CallGem ReadMouseState
    adda.l #12,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Draws a box that grows: `graf_growbox`.
;; In: a7 = the stack, with the return address, and two rectangles, the small one and the large one
;; Uses: d0-d2, a0-a2
.proc GrowBoxAndYield
    .enum Frame
        SMALL_AREA = 8
        LARGE_AREA = $10
    .endenum
    link a6,#-4
    move.l a6,[a7]
    addi.l #Frame::LARGE_AREA,[a7]
    move.l a6,-[a7]
    addq.l #Frame::SMALL_AREA,[a7]
    CallGem GrowBox
    addq.l #4,a7
    CallGem GiveWay
    ReturnGem 0
.endproc

;; Draws a box that shrinks: `graf_shrinkbox`.
;; In: a7 = the stack, with the return address, and two rectangles, the small one and the large one
;; Uses: d0-d2, a0-a2
.proc ShrinkBoxAndYield
    .enum Frame
        SMALL_AREA = 8
        LARGE_AREA = $10
    .endenum
    link a6,#-4
    move.l a6,[a7]
    addi.l #Frame::LARGE_AREA,[a7]
    move.l a6,-[a7]
    addq.l #Frame::SMALL_AREA,[a7]
    CallGem ShrinkBox
    addq.l #4,a7
    CallGem GiveWay
    ReturnGem 0
.endproc

;; Shows a menu's title as selected or as normal: `menu_tnormal`, with 1 for normal.
;; In: a7 = the stack, with the return address, the menu's tree, the title, and 1 for normal or 0 for selected, two
;;   words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc SetMenuTitleAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        TITLE = $C
        IS_NORMAL = $E
    .endenum
    link a6,#-6
    move.w #1,[a7]
    move.w #1,-[a7]
    tst.w [Frame::IS_NORMAL,a6]
    beq IsSelected
    clr.w -[a7]
    bra HasState
    IsSelected:
    move.w #1,-[a7]
    HasState:
    move.w #ObjectState::SELECTED,-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObjectState
    adda.l #12,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Shows a menu bar or takes it away: `menu_bar`.
;; In: a7 = the stack, with the return address, the menu's tree, and 1 to show it or 0 to take it away, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ShowMenuBarAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        SHOWS = $C
    .endenum
    link a6,#-6
    move.w [Frame::SHOWS,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ShowMenuBar
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Sets or takes back the check mark before a menu's line: `menu_icheck`.
;; In: a7 = the stack, with the return address, the menu's tree, the line, and 1 to set the mark or 0 to take it back,
;;   two words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc CheckMenuItemAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        ITEM = $C
        CHECKS = $E
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w [Frame::CHECKS,a6],-[a7]
    move.w #ObjectState::CHECKED,-[a7]
    move.w [Frame::ITEM,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObjectState
    .if TOS_VERSION < $102
    adda.l #12,a7
    .else
    adda.l #14,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Makes a menu's line one that can be chosen, or not: `menu_ienable`. When bit 15 of the object's number is set, the
;; line is drawn at once.
;; In: a7 = the stack, with the return address, the menu's tree, the line, and 1 when it can be chosen and otherwise
;;   0, two words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc EnableMenuItemAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        ITEM = $C
        ENABLES = $E
    .endenum
    link a6,#-6
    clr.w [a7]
    move.w [Frame::ITEM,a6],d0
    and.w #$8000,d0
    bne DrawIt
    clr.w -[a7]
    bra HasChoice
    DrawIt:
    move.w #1,-[a7]
    HasChoice:
    tst.w [Frame::ENABLES,a6]
    beq IsDisabled
    clr.w -[a7]
    bra HasState
    IsDisabled:
    move.w #1,-[a7]
    HasState:
    move.w #ObjectState::DISABLED,-[a7]
    move.w [Frame::ITEM,a6],-[a7]
    andi.w #$7FFF,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObjectState
    adda.l #12,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Tells an object's place on the screen: `objc_offset`.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for its place, two
;;   words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc FindObjectPlaceAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        OBJECT = $C
        X = $E
        Y = $12
    .endenum
    link a6,#-6
    move.l [Frame::Y,a6],[a7]
    move.l [Frame::X,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlace
    adda.l #10,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Moves an object among those with the same parent: `objc_order`.
;; In: a7 = the stack, with the return address, the tree, the object, and its new place, 0 for the lowest or -1 for
;;   the highest, two words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ReorderObjectAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        OBJECT = $C
        PLACE = $E
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    move.w [Frame::PLACE,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem ReorderObject
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Finds the object at a place: `objc_find`.
;; In: a7 = the stack, with the return address, the tree, the object to start with, how many levels to look below it,
;;   and the place, four words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc FindObjectAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
        X = $10
        Y = $12
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::DEPTH,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Adds an object to another one: `objc_add`.
;; In: a7 = the stack, with the return address, the tree, the object that gets another one, and this other one, two
;;   words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc AddObjectAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        PARENT = $C
        OBJECT = $E
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    move.w [Frame::OBJECT,a6],[a7]
    move.w [Frame::PARENT,a6],-[a7]
    .else
    move.l [Frame::PARENT,a6],-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem AddObject
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Draws the objects of a tree: `objc_draw`.
;; In: a7 = the stack, with the return address, the tree's address, the first object's number, how many levels to draw
;;   below it, and the rectangle to draw in, four words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc DrawObjectsAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        OBJECT = $C
        DEPTH = $E
        AREA = $10
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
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
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Changes an object's state and draws it: `objc_change`.
;; In: a7 = the stack, with the return address, the tree, the object, a word that isn't used, the rectangle to draw
;;   in, four words, the new state, and 1 to draw it or 0 not to, two words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc ChangeObjectAndYield
    .enum Frame
        RESULT = -2
        TREE = 8
        OBJECT = $C
        UNUSED = $E
        AREA = $10
        STATE = $18
        DRAWS = $1A
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    move.w [Frame::DRAWS,a6],[a7]
    move.w [Frame::STATE,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Gives back the memory of the Desktop's resource: `rsrc_free`.
.proc FreeResourceAndYield
    link a6,#-6
    move.l #DesktopGlobals,[a7]
    CallGem FreeResource
    move.w d0,[-2,a6]
    CallGem GiveWay
    move.w [-2,a6],d0
    ReturnGem 0
.endproc

;; Tells the address of a part of the Desktop's resource: `rsrc_gaddr`.
;; In: a7 = the stack, with the return address, the kind, <TREE_RESOURCE> and the ones behind it, the number, two
;;   words, and the address for that of the part
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc FindResourceAndYield
    .enum Frame
        RESULT = -2
        KIND = 8
        NUMBER = $A
        ADDRESS = $C
    .endenum
    link a6,#-6
    move.l [Frame::ADDRESS,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::NUMBER,a6],-[a7]
    move.w [Frame::KIND,a6],-[a7]
    .else
    move.l [Frame::KIND,a6],-[a7]
    .endif
    move.l #DesktopGlobals,-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Sets the program that runs next: `shel_write`.
;; In: a7 = the stack, with the return address, not 0 to run it or 0 to return to the Desktop, not 0 when it uses GEM,
;;   and a word that is 0 in TOS 1.00 to run it at once and that TOS 1.02 doesn't use, three words, and the addresses of
;;   its path and its command line
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc SetProgramToRunAndYield
    .enum Frame
        RESULT = -2
        RUNS = 8
        USES_GEM = $A
        WAITS = $C
        PROGRAM = $E
        COMMAND = $12
    .endenum
    link a6,#-6
    move.l [Frame::COMMAND,a6],[a7]
    move.l [Frame::PROGRAM,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::WAITS,a6],-[a7]
    move.w [Frame::USES_GEM,a6],-[a7]
    .else
    move.l [Frame::USES_GEM,a6],-[a7]
    .endif
    move.w [Frame::RUNS,a6],-[a7]
    CallGem SetProgramToRun
    adda.l #10,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Reads the text of DESKTOP.INF that the AES keeps: `shel_get`.
;; In: a7 = the stack, with the return address, the address for the text, and how many bytes, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc GetDesktopTextAndYield
    .enum Frame
        RESULT = -2
        TEXT = 8
        BYTES = $C
    .endenum
    link a6,#-6
    move.w [Frame::BYTES,a6],[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem GetDesktopText
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Gives the text of DESKTOP.INF to the AES: `shel_put`.
;; In: a7 = the stack, with the return address, the address of the text, and how many bytes, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc PutDesktopTextAndYield
    .enum Frame
        RESULT = -2
        TEXT = 8
        BYTES = $C
    .endenum
    link a6,#-6
    move.w [Frame::BYTES,a6],[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem PutDesktopText
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Takes a window from the screen: `wind_close`.
;; In: a7 = the stack, with the return address, the window, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc CloseWindowAndYield
    .enum Frame
        RESULT = -2
        WINDOW = 8
    .endenum
    link a6,#-6
    move.w [Frame::WINDOW,a6],[a7]
    CallGem CloseWindow
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Gives a window's number back: `wind_delete`.
;; In: a7 = the stack, with the return address, the window, a word
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc DeleteWindowAndYield
    .enum Frame
        RESULT = -2
        WINDOW = 8
    .endenum
    link a6,#-6
    move.w [Frame::WINDOW,a6],[a7]
    CallGem DeleteWindow
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Tells which window is at a place: `wind_find`.
;; In: a7 = the stack, with the return address, the place, two words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc FindWindowAtAndYield
    .enum Frame
        RESULT = -2
        X = 8
        Y = $A
    .endenum
    link a6,#-6
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    CallGem FindWindowAt
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Keeps the screen or the mouse for the Desktop, or gives them free: `wind_update`.
;; In: a7 = the stack, with the return address, what to do, a word: 0 or 1 for the screen, 2 or 3 for the mouse, odd
;;   to keep it
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc LockScreenAndYield
    .enum Frame
        RESULT = -2
        WORK = 8
    .endenum
    link a6,#-6
    move.w [Frame::WORK,a6],[a7]
    CallGem LockScreen
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Gets a new window: `wind_create`.
;; In: a7 = the stack, with the return address, the parts of its frame, a word, and the largest rectangle for it, four
;;   words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc CreateWindowAndYield
    .enum Frame
        RESULT = -2
        PARTS = 8
        AREA = $A
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w [Frame::PARTS,a6],-[a7]
    CallGem CreateWindow
    addq.l #2,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Shows a window: `wind_open`.
;; In: a7 = the stack, with the return address, the window, a word, and its rectangle, four words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc OpenWindowAndYield
    .enum Frame
        RESULT = -2
        WINDOW = 8
        AREA = $A
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem OpenWindow
    addq.l #2,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Reads one of a window's rectangles.
;; In: a7 = the stack, with the return address, the window, the rectangle, <WindowField>, two words, and four
;;   addresses for it, words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc GetWindowArea
    .enum Frame
        RESULT = -$A
        NOW = -8
        WINDOW = 8
        FIELD = $A
        X = $C
        Y = $10
        WIDTH = $14
        HEIGHT = $18
    .endenum
    link a6,#-$E
    move.l a6,[a7]
    subq.l #-Frame::NOW,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::FIELD,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    .else
    move.l [Frame::WINDOW,a6],-[a7]
    .endif
    CallGem GetWindowField
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    movea.l [Frame::X,a6],a0
    move.w [Frame::NOW,a6],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [Frame::NOW + 2,a6],[a0]
    movea.l [Frame::WIDTH,a6],a0
    move.w [Frame::NOW + 4,a6],[a0]
    movea.l [Frame::HEIGHT,a6],a0
    move.w [Frame::NOW + 6,a6],[a0]
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Changes something about a window: `wind_set`.
;; In: a7 = the stack, with the return address, the window, what to change, <WindowField>, and its new values, up to
;;   six words in all
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc SetWindowFieldAndYield
    .enum Frame
        RESULT = -2
        WINDOW = 8
        FIELD = $A
        VALUES = $C
    .endenum
    link a6,#-6
    move.l a6,[a7]
    addi.l #Frame::VALUES,[a7]
    .if TOS_VERSION < $102
    move.w [Frame::FIELD,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    .else
    move.l [Frame::WINDOW,a6],-[a7]
    .endif
    CallGem SetWindowField
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Works out a window's size from that of its inside, or the other way: `wind_calc`.
;; In: a7 = the stack, with the return address, 0 for the size of the window or 1 for that of its inside, the parts of
;;   its frame, the rectangle that is known, six words, and four addresses for the other one, words
;; Out: d0 = what the AES's call returns
;; Uses: d1-d2, a0-a2
.proc FindWindowSizeAndYield
    .enum Frame
        RESULT = -2
        WORK = 8
        PARTS = $A
        X = $C
        Y = $E
        WIDTH = $10
        HEIGHT = $12
        NEW_X = $14
        NEW_Y = $18
        NEW_WIDTH = $1C
        NEW_HEIGHT = $20
    .endenum
    link a6,#-6
    move.l [Frame::NEW_HEIGHT,a6],[a7]
    move.l [Frame::NEW_WIDTH,a6],-[a7]
    move.l [Frame::NEW_Y,a6],-[a7]
    move.l [Frame::NEW_X,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::PARTS,a6],-[a7]
    move.w [Frame::WORK,a6],-[a7]
    .else
    move.l [Frame::WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.l [Frame::WORK,a6],-[a7]
    .endif
    CallGem FindWindowSize
    adda.l #24,a7
    move.w d0,[Frame::RESULT,a6]
    CallGem GiveWay
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc
