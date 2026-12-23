; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Toolbox Event Manager and the list of windows ($410F30-$411237 and $40B4FC-$40B87F)
;;
;; What the user does reaches a program by <GetNextEventRoutine>: first the changes of the active window, then the
;; events of the Operating System's queue (<GetOSEvent>), and last the windows that have to be drawn again. A journaling
;; driver can record what these calls return, or play it back (<Journal>).
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the journal's codes.

;; What <Journal> asks of the journaling driver, as <IoParam::CONTROL_CODE>: to give what was recorded.
;; Also: jPlayCtl (INSIDEMAC3)
JOURNAL_PLAY = 16

;; What <Journal> asks to have it record.
;; Also: jRecordCtl (INSIDEMAC3)
JOURNAL_RECORD = 17

;; The bytes of the parameter block that <Journal> makes.
JOURNAL_BLOCK_BYTES = 40

;; Which call's result <Journal> has.
.enum JournalCode
    ;; <TickCount>'s.
    ;; Also: jcTickCount (INSIDEMAC3)
    TICKS = 0
    ;; <GetMouse>'s.
    ;; Also: jcGetMouse (INSIDEMAC3)
    MOUSE = 1
    ;; <ButtonRoutine>'s.
    ;; Also: jcButton (INSIDEMAC3)
    BUTTON = 2
    ;; <GetKeys>'s.
    ;; Also: jcGetKeys (INSIDEMAC3)
    KEYS = 3
    ;; That of <GetNextEventRoutine> and <EventAvail>.
    ;; Also: jcEvent (INSIDEMAC3)
    EVENT = 4
.endenum

;; The event for a window that has to be drawn again.
;; Also: updateEvt (INSIDEMAC3)
WINDOW_UPDATE = 6

;; The event for a window that becomes the active one, or no longer is.
;; Also: activateEvt (INSIDEMAC3)
WINDOW_ACTIVATE = 8

;; Of the low byte of an event's modifiers, for <WINDOW_ACTIVATE>: the window becomes the active one.
ACTIVATES = 1

;; Added there if the active window changes from a program's to a desk accessory's, or the other way.
CHANGES_OWNER = 2

;; A type of resource, 'FKEY': a routine for a digit that is typed with Command and Shift.
KEY_ROUTINE_RESOURCE = 'F' << 24 | 'K' << 16 | 'E' << 8 | 'Y'

;; The digits that a routine can be for: 0 to 9.
DIGITS = 10

;; The last digit that ejects a drive's disk if there is no routine for it: 1 and 2 do.
LAST_EJECT_DIGIT = 2

;; The frame of <StillDown> and <WaitMouseUp>, from A6.
.enum ButtonFrame
    ;; Room for an event, an <EventRecord>.
    EVENT = -20
    LOCALS = -20
    ;; The result, a Boolean: a word, whose high byte says.
    RESULT = 8
.endenum

;; The parameters of <FindEvent>, from A6.
.enum EventCall
    ;; Where to put the event, an <EventRecord>.
    EVENT = 8
    ;; The kinds that are asked for, a word with a bit for each.
    KINDS = 12
    ;; Whether there is one, a Boolean: a word, whose high byte says.
    RESULT = 14
.endenum

;; Gets which keys are down: the GetKeys trap.
;; In: 4(a7) = where to put them, 16 bytes with a bit for each key by its code
;; Out: a7 = without the parameter
;; Keeps: d2-d7, a2-a6
.proc GetKeys
    movea.l [4,a7],a1
    lea [KeysHeld].w,a0
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    movea.l [4,a7],a1
    moveq #JournalCode::KEYS,d1
    bsr Journal
    move.l [a7]+,[a7]
    rts
.endproc

;; Says whether the mouse's button is down: the Button trap.
;; Out: (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte while it is down
;; Keeps: d2-d7, a2-a7
.proc ButtonRoutine
    lea [4,a7],a1
    clr.w [a1]
    tst.b [MouseButton].w
    bmi Known
    addq.b #1,[a1]
    Known:
    moveq #JournalCode::BUTTON,d1
    bra Journal
.endproc

;; Gets the ticks since the system started: the TickCount trap. It goes on into <Journal>.
;; Out: (a7) = the ticks, a long that the caller has made room for
;; Keeps: d2-d7, a2-a7
.proc TickCount
    lea [4,a7],a1
    move.l [Ticks].w,[a1]
    moveq #JournalCode::TICKS,d1
.endproc

;; Has the journaling driver record a call's result or replace it with what was recorded, if <JournalFlag> asks for it:
;; to record above 0, and to play back below 0. If the driver can't, that ends, and the cursor follows the mouse again.
;; In: a1 = the call's result, d1 = whose it is, a word (<JournalCode>), d3 = for <JournalCode::EVENT>, 0 if the event
;;   is taken out of the queue, or -1: a word
;; Keeps: d2-d7, a1-a7
.proc Journal
    move.w [JournalFlag].w,d0
    beq Done
    bpl Record
    moveq #JOURNAL_PLAY,d0
    bra Ask
    Record:
    moveq #JOURNAL_RECORD,d0

    ; A parameter block for the driver, with the result's address and the code in its parameters.
    Ask:
    suba.w #JOURNAL_BLOCK_BYTES,a7
    lea [IoParam::REFERENCE,a7],a0
    move.w [JournalRef].w,[a0]+
    move.w d0,[a0]+
    move.l a1,[a0]+
    move.w d1,[a0]+
    move.w d3,[a0]+
    movea.l a7,a0
    Trap Control
    adda.w #JOURNAL_BLOCK_BYTES,a7
    bne Failed
    rts
    Failed:
    clr.w [JournalFlag].w
    st [CursorFollows].w
    Done:
    rts
.endproc

;; Gets where the mouse is, in the port's coordinates: the GetMouse trap.
;; In: 4(a7) = where to put the point
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc GetMouse
    movea.l [4,a7],a1
    move.l [MousePosition].w,[a1]
    moveq #JournalCode::MOUSE,d1
    bsr Journal
    move.l [4,a7],-[a7]
    Trap GlobalToLocal
    move.l [a7]+,[a7]
    rts
.endproc

;; Says whether the mouse's button is still down since it was pressed: the StillDown trap. That is so if it is down and
;; no event of the button waits in the queue.
;; Out: (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte if it is
;; Keeps: d3-d7, a2-a7
.proc StillDown
    link a6,#ButtonFrame::LOCALS
    clr.w [ButtonFrame::RESULT,a6]
    subq.w #2,a7
    Trap Button
    tst.w [a7]+
    beq Done
    subq.w #2,a7
    move.w #1 << MOUSE_UP | 1 << MOUSE_DOWN | 1,-[a7]
    pea [ButtonFrame::EVENT,a6]
    Trap EventAvail
    tst.w [a7]+
    bne Done
    addq.b #1,[ButtonFrame::RESULT,a6]
    Done:
    unlk a6
    rts
.endproc

;; Says whether the mouse's button is still down since it was pressed, as <StillDown>, and if not, takes the event of
;; its release out of the queue: the WaitMouseUp trap. It doesn't wait.
;; Out: (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte if it is still down
;; Keeps: d3-d7, a2-a7
.proc WaitMouseUp
    link a6,#ButtonFrame::LOCALS
    clr.w -[a7]
    Trap StillDown
    move.w [a7]+,[ButtonFrame::RESULT,a6]
    bne Done
    subq.w #2,a7
    move.w #1 << MOUSE_UP,-[a7]
    pea [ButtonFrame::EVENT,a6]
    Trap GetNextEvent
    Done:
    unlk a6
    rts
.endproc

;; Gets the next event of the kinds asked for and leaves it in the queue: the EventAvail trap.
;; In: 4(a7) = where to put it (<EventRecord>), 8(a7) = the kinds, a word with a bit for each
;; Out: a7 = without the parameters, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if there is one
;; Keeps: d3-d7, a2-a6
.proc EventAvail
    moveq #-1,d0
    bra FindEvent
.endproc

;; Takes the next event of the kinds asked for: the GetNextEvent trap. What the routine of <AlarmHook> does comes after
;; it.
;; In: 4(a7) = where to put it (<EventRecord>), 8(a7) = the kinds, a word with a bit for each
;; Out: a7 = without the parameters, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if there is an event for the program
;; Keeps: d3-d7, a2-a6
.proc GetNextEventRoutine
    movem.l [a7]+,d0-d2

    ; The parameters once more, over the return address and the event's address for the hook.
    subq.w #2,a7
    move.l d0,-[a7]
    move.l d1,-[a7]
    movem.l d1-d2,-[a7]
    moveq #0,d0
    bsr FindEvent

    ; The hook's routine, if there is one, gets the event in A1 and the result in D0, and returns to the caller.
    move.w [a7]+,d0
    movea.l [a7]+,a1
    move.w d0,[4,a7]
    move.l [AlarmHook].w,-[a7]
    bne Finish
    addq.w #4,a7
    Finish:
    rts
.endproc

;; Finds the next event for <EventAvail> and <GetNextEventRoutine>. Only the second one handles what the system does by
;; itself: it draws again what an alert has covered, gives desk accessories their events, and does what Command, Shift
;; and a digit ask for.
;; In: 4(a7) = where to put the event (<EventRecord>), 8(a7) = the kinds, a word with a bit for each, d0 = 0 to take the
;;   event, or -1 to leave it
;; Out: a7 = without the parameters, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if there is one
;; Keeps: d3-d7, a2-a6
.proc FindEvent
    link a6,#0
    movem.l d3/a3,-[a7]
    move.l d0,d3
    bne Uncovered

    ; What a system error's alert was over has to be drawn again.
    bset #7,[AlertUncovered].w
    bne Uncovered
    tst.b [NoWindows].w
    bne Uncovered
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.l [WMgrPort].w,-[a7]
    Trap SetPort
    subq.w #4,a7
    Trap FrontWindow
    subq.w #4,a7
    Trap NewRgn
    movea.l [a7],a3
    pea [DSAlertRect].w
    Trap RectRgn
    move.l a3,-[a7]
    Trap PaintBehind
    move.l a3,-[a7]

    ; The port's address was pushed before the first call.
    Trap DisposRgn
    Trap SetPort

    ; A window's activation comes first.
    Uncovered:
    clr.w [EventCall::RESULT,a6]
    movea.l [EventCall::EVENT,a6],a3
    move.w [EventCall::KINDS,a6],d0
    movea.l a3,a0
    bsr.w FindActivation
    beq NotActivation
    addq.b #1,[EventCall::RESULT,a6]
    bra Found

    ; Then what the queue has.
    NotActivation:
    move.w [EventCall::KINDS,a6],d0
    movea.l a3,a0
    tst.w d3
    bpl Take
    Trap OSEventAvail
    bra Journaled
    Take:
    Trap GetOSEvent
    Journaled:
    movea.l a3,a1
    moveq #JournalCode::EVENT,d1
    bsr.w Journal
    tst.w [a3]
    beq NothingQueued
    addq.b #1,[EventCall::RESULT,a6]
    bra Found

    ; And last a window that has to be drawn again.
    NothingQueued:
    move.w [EventCall::KINDS,a6],d0
    btst #WINDOW_UPDATE,d0
    beq Found
    clr.w -[a7]
    move.l a3,-[a7]
    Trap CheckUpdate
    move.w [a7]+,[EventCall::RESULT,a6]
    Found:
    tst.w d3
    .if SE_ROM
    bmi ForProgram
    .else
    bmi Finish
    .endif
    tst.w [EventCall::RESULT,a6]
    .if SE_ROM
    beq ForProgram
    .else
    beq Finish
    .endif

    ; A desk accessory may take the event, in the Macintosh SE after the digits.
    .if SE_ROM = 0
    tst.b [SEvtEnb].w
    beq ForProgram
    subq.w #2,a7
    move.l a3,-[a7]
    Trap SystemEvent
    tst.w [a7]+
    bne NotForProgram
    .endif

    ; Command, Shift and a digit, without Option: the character is the digit's value itself, or in the Macintosh SE
    ; the digit.
    .if SE_ROM = 0
    ForProgram:
    .endif
    moveq #MODIFIER_KEYS,d1
    and.b [EventRecord::MODIFIERS,a3],d1
    subq.b #COMMAND_SHIFT,d1
    bne Finish
    move.b [EventRecord::MESSAGE + 3,a3],d1
    .if SE_ROM
    subi.b #'0',d1
    .endif
    cmpi.b #DIGITS,d1
    bcc Finish
    move.w [a3],d0
    subq.w #KEY_UP,d0
    beq Handled
    addq.w #KEY_UP - KEY_DOWN,d0
    bne Finish

    ; The digit's routine.
    subq.w #4,a7
    move.l #KEY_ROUTINE_RESOURCE,-[a7]
    move.w d1,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    bne RunRoutine

    ; There is none. The digits 1 and 2 eject a disk, and in the Macintosh SE 0 the third drive's.
    .if SE_ROM = 0
    tst.w d1
    beq Handled
    .endif
    cmpi.w #LAST_EJECT_DIGIT,d1
    bgt Handled
    .if SE_ROM
    tst.w d1
    bmi Handled
    bne HasDrive
    moveq #3,d1
    HasDrive:
    .endif
    moveq #EJECT_BY_KEYS,d2
    .if SE_ROM
    movea.l [EjectDriveVector].w,a0
    jsr [a0]
    .else
    jsr [EjectEntry]
    .endif
    bra Handled
    RunRoutine:
    movea.l d0,a0
    move.l [a0],d0
    beq Handled
    .if SE_ROM
    Trap HLock
    .else
    bset #LOCKED_BIT,[a0]
    .endif
    move.l a0,-[a7]
    movea.l [a0],a0
    jsr [a0]
    movea.l [a7]+,a0
    .if SE_ROM
    Trap HUnlock
    Handled:
    clr.w [a3]
    bra NotForProgram
    Finish:
    tst.b [SEvtEnb].w
    beq ForProgram
    subq.w #2,a7
    move.l a3,-[a7]
    Trap SystemEvent
    tst.w [a7]+
    beq ForProgram
    .else
    bclr #LOCKED_BIT,[a0]
    Handled:
    clr.w [a3]
    .endif
    NotForProgram:
    clr.w [EventCall::RESULT,a6]
    .if SE_ROM
    ForProgram:

    ; Once, 20 seconds after the startup, looks whether the inner SCSI disk is there now.
    btst #LOOK_FOR_DISK_BIT,[InnerDiskFlags].w
    beq NoLook
    cmpi.l #LOOK_FOR_DISK_TICKS,[Ticks].w
    bcs NoLook
    bclr #LOOK_FOR_DISK_BIT,[InnerDiskFlags].w
    bsr.w LookForInnerDisk
    .endif

    ; Without an event, the mouse's place still goes in the journal.
    .if SE_ROM
    NoLook:
    .else
    Finish:
    .endif
    tst.w [a3]
    bne Return
    pea [Scratch8].w
    Trap GetMouse
    Return:
    movem.l [a7]+,d3/a3
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Makes the event for a window that stops being the active one, or becomes it, if there is one: <CurDeactive>'s, and
;; after it <CurActivate>'s. When the event is taken, bit 7 of the variable's first byte is set, which makes it
;; negative.
;; In: d0 = the kinds of events asked for, a word, a0 = a3 = where to put the event (<EventRecord>), d3 = 0 to take it,
;;   or -1 to leave it: a word
;; Out: d1 = -1, or 0 if there is none, zero = set if there is none
;; Keeps: d3-d7, a2-a7
.proc FindActivation
    btst #WINDOW_ACTIVATE,d0
    beq None
    move.l [CurDeactive].w,d1
    bgt Deactivate
    move.l [CurActivate].w,d1
    ble None
    moveq #ACTIVATES,d2

    ; No kind is asked for, so this fills in only the time, the mouse and the keys.
    MakeEvent:
    moveq #0,d0
    Trap OSEventAvail
    move.w #WINDOW_ACTIVATE,[a0]+
    move.l d1,[a0]

    ; If one window goes and another comes, do they have different owners?
    move.l [CurDeactive].w,d0
    beq OwnerKnown
    move.w [DeactivatedKind].w,d0
    move.l [CurActivate].w,d1
    beq OwnerKnown
    movea.l d1,a0
    move.w [WindowRecord::KIND,a0],d1
    eor.w d0,d1
    bpl OwnerKnown
    addq.w #CHANGES_OWNER,d2
    OwnerKnown:
    move.w [EventRecord::MODIFIERS,a3],d0
    andi.w #~(ACTIVATES | CHANGES_OWNER) & $FFFF,d0
    or.w d2,d0
    move.w d0,[EventRecord::MODIFIERS,a3]
    tst.w d3
    bne Found
    lsr.w #1,d0
    bcc Deactivated
    bset #7,[CurActivate].w
    Found:
    moveq #-1,d1
    rts
    None:
    moveq #0,d1
    rts
    Deactivated:
    bset #7,[CurDeactive].w
    bra Found
    Deactivate:
    clr.w d2
    bra MakeEvent
.endproc

.if SE_ROM

;; When <GetNextEventRoutine> looks for the inner SCSI disk, in ticks after the startup.
LOOK_FOR_DISK_TICKS = 1200

;; How many ticks the disk has for its status.
STATUS_TICKS = 60

;; Asks the SCSI disk with the ID 0 whether it is ready, and has the next startup wait for it only if it is there.
;; Keeps: d3-d7, a2-a7
.proc LookForInnerDisk
    clr.l -[a7]
    clr.l -[a7] ; the command's bytes, all 0, which ask whether a device is ready
    move.w #ScsiCall::TAKE,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    bne Done
    clr.w -[a7]
    move.w #ScsiCall::SELECT,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    beq Selected
    movea.w #WaitCode::SET_SKIP,a0
    Trap InternalWait
    bra Done
    Selected:
    pea [2,a7]
    move.w #SCSI_COMMAND_BYTES,-[a7]
    move.w #ScsiCall::COMMAND,-[a7]
    Trap SCSIDispatch

    ; The status and the message, which don't matter.
    pea [2,a7]
    pea [8,a7]
    moveq #STATUS_TICKS,d0
    move.l d0,-[a7]
    move.w #ScsiCall::COMPLETE,-[a7]
    Trap SCSIDispatch
    movea.w #WaitCode::CLEAR_SKIP,a0
    Trap InternalWait
    Done:
    addq.l #8,a7
    rts
.endproc

;; Gets a port's image. That of a port with colors, whose <BitMap::ROW_BYTES> are below 0, is behind a handle.
;; In: a0 = the port (<DrawingPort>)
;; Out: a0 = the image, a <BitMap>, or something that starts like one
;; Keeps: d0-d7, a1-a7
.proc GetPortImage
    addq.w #DrawingPort::BITS,a0
    tst.w [BitMap::ROW_BYTES,a0]
    bpl Done
    movea.l [a0],a0
    movea.l [a0],a0
    Done:
    rts
.endproc
.endif

;; Makes a relocatable block with a copy of a string: the NewString trap.
;; In: 4(a7) = the string's address
;; Out: a7 = without the parameter, (a7) = the block's handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc NewString
    bsr MeasureString
    Trap PtrToHand
    move.l a0,[8,a7]
    move.l [a7]+,[a7]
    rts
.endproc

;; Gets the string that a routine's caller gave it, and how many bytes it takes with its length.
;; In: 8(a7) = the string's address
;; Out: a0 = the string's address, d0 = the bytes
;; Keeps: d1-d7, a1-a7
.proc MeasureString
    movea.l [8,a7],a0
    moveq #0,d0
    move.b [a0],d0
    addq.w #1,d0
    rts
.endproc

;; Puts another string in a relocatable block, which gets its size: the SetString trap.
;; In: 4(a7) = the string's address, 8(a7) = the block's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetString
    movea.l [8,a7],a1
    bsr MeasureString
    Trap PtrToXHand
    bra DropTwoLongs
.endproc

;; Finds a window in the list of windows, and the one before it.
;; In: d0 = the window (<WindowRecord>), or 0 for the end of the list
;; Out: a1 = the window, or 0, a0 = the one before it, or 0 if it is the first
;; Keeps: d0-d7, a2-a7
.proc FindInList
    move.l d0,-[a7]
    movea.l [WindowList].w,a1
    suba.l a0,a0
    NextWindow:
    cmpa.l [a7],a1
    beq Found
    movea.l a1,a0
    movea.l [WindowRecord::NEXT,a0],a1
    move.l a1,d0
    bne NextWindow
    Found:
    move.l [a7]+,d0
    rts
.endproc

;; Puts a window in the list of windows. It goes on into <DropTwoLongs>.
;; In: 4(a7) = the window that it goes behind, or 0 for the end of the list, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc LinkWindow
    move.l [8,a7],d1
    movea.l d1,a1
    clr.l [WindowRecord::NEXT,a1]
    tst.l [WindowList].w
    bne NotFirst
    move.l d1,[WindowList].w
    bra DropTwoLongs
    NotFirst:
    move.l [4,a7],d0
    beq AtEnd
    movea.l d0,a0
    move.l [WindowRecord::NEXT,a0],[WindowRecord::NEXT,a1]
    move.l a1,[WindowRecord::NEXT,a0]
    bra DropTwoLongs
    AtEnd:
    moveq #0,d0
    bsr FindInList
    move.l d1,[WindowRecord::NEXT,a0]
.endproc

;; Returns to the caller of a routine that has jumped here, without the routine's 8 bytes of parameters.
;; In: 4(a7) = the parameters, two longs
;; Out: a0 = the address it returns to, a7 = without the parameters
;; Keeps: d0-d7, a1-a6
.proc DropTwoLongs
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Takes a window out of the list of windows.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d2-d7, a2-a6
.proc UnlinkWindow
    move.l [4,a7],d0
    bsr FindInList
    move.l a0,d1
    bne Unlink

    ; It is the first. This address has <WindowList> where a window has the next one.
    lea [WindowList - WindowRecord::NEXT].w,a0
    Unlink:
    movea.l d0,a1
    move.l [WindowRecord::NEXT,a1],[WindowRecord::NEXT,a0]
    bra CalcVis::DropParameter
.endproc
