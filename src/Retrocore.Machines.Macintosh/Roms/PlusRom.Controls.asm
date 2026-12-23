; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Control Manager ($412D18-$413353 and $40D346-$40D957)
;;
;; A window's controls, such as buttons and scroll bars, are a list that starts with the one made last
;; (<WindowRecord::CONTROLS>). Each is a <ControlRecord>, whose definition procedure draws it and says which part of it
;; a point is in (<CallControl>). A control is drawn in its window's port.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the messages to the definition procedures.

;; What a control's definition procedure is asked to do. It gets the kind's variation, the control's handle, the message
;; and a long.
.enum ControlMessage
    ;; To draw a part, whose number is the long, or for 0 the whole control.
    ;; Also: drawCtlMsg (INSIDEMAC3)
    DRAW = 0
    ;; To say which part a point is in, or 0. The long is the point.
    ;; Also: hitCtlMsg (INSIDEMAC3)
    HIT = 1
    ;; To find the control's region. The long is a region's handle, and if its highest bit is set the region is that of
    ;; the part that shows the value.
    ;; Also: calcCtlMsg (INSIDEMAC3)
    REGION = 2
    ;; To do what it has to for a new control.
    ;; Also: newCtlMsg (INSIDEMAC3)
    MAKE = 3
    ;; To do what it has to when the control goes.
    ;; Also: dispCtlMsg (INSIDEMAC3)
    DISPOSE = 4
    ;; To set the value by how far the part that shows it was dragged, which is the long.
    ;; Also: posCtlMsg (INSIDEMAC3)
    POSITION = 5
    ;; To say how that part may be dragged. The long is a <PartDrag>'s address.
    ;; Also: thumbCtlMsg (INSIDEMAC3)
    LIMITS = 6
    ;; To drag the control, or a part if the long isn't 0. It returns 0 if it leaves that to the ROM.
    ;; Also: dragCtlMsg (INSIDEMAC3)
    DRAG = 7
    ;; To do what the control does while the mouse's button is held in a part, whose number is the long.
    ;; Also: trackCtlMsg (INSIDEMAC3)
    TRACK = 8
.endenum

;; The part that shows a control's value and can be dragged, such as a scroll bar's box. Any part from 128 on is
;; dragged.
;; Also: inThumb (INSIDEMAC3)
VALUE_PART = 129

;; The bytes of a <ControlRecord> without its title's characters.
EMPTY_CONTROL_BYTES = ControlRecord::TITLE + 1

;; The parameters' bytes for <NewControl>.
NEW_CONTROL_BYTES = 26

;; An icon's height and width in points.
ICON_POINTS = 32

;; What <ControlMessage::LIMITS> gives.
.enum PartDrag
    ;; The rectangle that the mouse is kept in. When the definition procedure is asked, it has the mouse's point first.
    LIMIT = 0
    ;; The rectangle that the mouse may leave that for.
    SLOP = 8
    ;; One of <DragAxis>: a word.
    AXIS = 16
.endenum

;; The parameters of <NewControl>, from A6.
.enum NewControlCall
    ;; The long for <ControlRecord::REFERENCE>.
    REFERENCE = 8
    ;; 16 times the number of its definition procedure, and in the low four bits the variation: a word.
    DEFINITION = 12
    ;; The greatest setting: a word.
    HIGHEST = 14
    ;; The least setting: a word.
    LOWEST = 16
    ;; The setting: a word.
    VALUE = 18
    ;; Whether it is shown, a Boolean: a word, whose high byte says.
    VISIBLE = 20
    ;; The address of its title.
    TITLE = 22
    ;; The address of its rectangle, in the window's coordinates.
    BOUNDS = 26
    ;; The window.
    WINDOW = 30
    ;; The result: the control's handle.
    RESULT = 34
.endenum

;; The parameters of <DragControl>, from A6.
.enum DragControlCall
    ;; One of <DragAxis>: a word.
    AXIS = 8
    ;; The address of the rectangle that the mouse may leave <DragControlCall::LIMIT> for.
    SLOP = 10
    ;; The address of the rectangle that the mouse is kept in.
    LIMIT = 14
    ;; Where the mouse's button was pressed, a point.
    START = 18
    ;; The control's handle.
    CONTROL = 22
.endenum

;; The parameters of <TrackControl> and its frame, from A6.
.enum TrackControlCall
    ;; How a part is dragged, a <PartDrag>.
    PART_DRAG = -28
    LOCALS = -28
    ;; Where the mouse is, a point.
    MOUSE = -8
    ;; The routine to call while the button is held, 0 for none, or -1 for the control's.
    ACTION = 8
    ;; Where the button was pressed, a point.
    START = 12
    ;; The control's handle.
    CONTROL = 16
    ;; The part that the button was let go in or that was dragged, or 0: a word.
    RESULT = 20
.endenum

;; The parameters of <UpdtControl> and <DrawControls> and their frame, from A6.
.enum DrawControlsCall
    ;; The port's pen, a copy.
    PEN = -24
    LOCALS = -24
    ;; For <UpdtControl>, the region's handle, and for <DrawControls> the window.
    REGION = 8
    ;; For <UpdtControl>, the window.
    WINDOW = 12
.endenum

;; The parameters of <FindControl> and its frame, from A6.
.enum FindControlCall
    LOCALS = -4
    ;; Where to put the control's handle.
    CONTROL = 8
    ;; The window.
    WINDOW = 12
    ;; The point.
    PLACE = 16
    ;; The part, or 0: a word.
    PART = 20
.endenum

;; Draws an icon: the PlotIcon trap.
;; In: 4(a7) = the icon's handle, or 0 to draw nothing, 8(a7) = the address of the rectangle that it is drawn in,
;;   whatever its size
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc PlotIconRoutine
    lea [IconImage].w,a1
    move.l [4,a7],d0
    beq Done
    movea.l d0,a0
    move.l [a0],[a1]+
    move.w #ICON_POINTS / 8,[a1]+
    clr.l [a1]+
    move.l #ICON_POINTS << 16 | ICON_POINTS,[a1]
    move.l [8,a7],d1
    lea [IconImage].w,a1
    move.l a1,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    pea [DrawingPort::BITS,a0]
    pea [BitMap::BOUNDS,a1]
    move.l d1,-[a7]
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    Done:
    bra.w SetItemMark::Done
.endproc

;; Makes a control in a window, and draws it: the NewControl trap.
;; In: 4(a7) = the parameters, <NEW_CONTROL_BYTES> bytes (<NewControlCall>)
;; Out: a7 = without the parameters, (a7) = the control's handle (<ControlRecord>), a long that the caller has made room
;;   for
;; Keeps: d3-d7, a2-a6
.proc NewControl
    link a6,#0
    movem.l a2-a4,-[a7]

    ; A4 goes down through the parameters, which are in the record's order.
    lea [NewControlCall::RESULT,a6],a4
    moveq #EMPTY_CONTROL_BYTES,d0
    moveq #0,d1
    movea.l [NewControlCall::TITLE,a6],a0
    move.b [a0],d1
    add.l d1,d0
    Trap NewHandle
    movea.l a0,a3
    move.l a0,[a4]
    movea.l [a3],a2

    ; It becomes the first of the window's controls.
    movea.l -[a4],a1
    move.l a1,[ControlRecord::WINDOW,a2]
    move.l [WindowRecord::CONTROLS,a1],[a2]
    move.l a3,[WindowRecord::CONTROLS,a1]
    lea [ControlRecord::RECTANGLE,a2],a1
    movea.l -[a4],a0
    move.l [a0]+,[a1]+
    move.l [a0],[a1]

    ; Hidden for now, so that setting the title draws nothing.
    clr.b [ControlRecord::VISIBLE,a2]
    move.l a3,-[a7]
    move.l -[a4],-[a7]
    Trap SetCTitle

    ; The rest of the record, field by field.
    movea.l [a3],a2
    lea [ControlRecord::VISIBLE,a2],a0
    subq.w #2,a4
    tst.b [a4]
    sne [a0]+
    clr.b [a0]+
    move.w -[a4],[a0]+
    move.w -[a4],[a0]+
    move.w -[a4],[a0]+

    ; The definition procedure, or number 0 if there is none of that number.
    move.w -[a4],d0
    lsr.w #4,d0
    GetDefinition:
    subq.w #4,a7
    move.l #CONTROL_RESOURCE,-[a7]
    move.w d0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    moveq #0,d0
    movea.l [a3],a0
    lea [ControlRecord::DEFINITION,a0],a0
    move.l [a7]+,[a0]
    beq GetDefinition
    move.w [a4],d0
    andi.w #VARIATION,d0
    move.b d0,[a0]
    addq.w #4,a0

    ; <ControlRecord::DATA> and <ControlRecord::ACTION>.
    clr.l [a0]+
    clr.l [a0]+
    move.l -[a4],[a0]+
    moveq #ControlMessage::MAKE,d0
    bsr CallControl
    tst.b [NewControlCall::VISIBLE,a6]
    beq Done
    moveq #0,d1
    bsr DrawPart
    Done:
    movem.l [a7]+,a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #NEW_CONTROL_BYTES,a7
    jmp [a0]
.endproc

;; Draws a control's part, if the control is shown and its rectangle touches the window's, which the Macintosh SE
;; doesn't look at. It goes on into <CallControl>.
;; In: a3 = the control's handle, d1 = the part, or 0 for all
;; Out: d0 = changed
;; Keeps: d3-d7, a2-a7
.proc DrawPart
    moveq #ControlMessage::DRAW,d0
    movea.l [a3],a0
    tst.b [ControlRecord::VISIBLE,a0]
    .if SE_ROM = 0
    beq CallControl::Return
    movem.l d0-d1,-[a7]

    ; Room for the result and the rectangle.
    suba.l #2 + 8,a7
    pea [ControlRecord::RECTANGLE,a0]
    movea.l [ControlRecord::WINDOW,a0],a1
    pea [DrawingPort::RECTANGLE,a1]
    pea [2 * 4 + 2,a7]
    Trap SectRect
    tst.b [a7]+
    adda.l #8,a7
    movem.l [a7]+,d0-d1
    .endif
    beq CallControl::Return
.endproc

;; Calls a control's definition procedure with the control's window as the port in use. It is loaded first if it has
;; been purged, and locked meanwhile.
;; In: a3 = the control's handle, d0 = one of <ControlMessage>, a word, d1 = the message's long
;; Out: d0 = the procedure's answer
;; Keeps: d3-d7, a2-a7
.proc CallControl
    bsr.w UseControlPort
    clr.l -[a7]
    movea.l [a3],a0
    moveq #0,d2
    move.b [ControlRecord::DEFINITION,a0],d2
    move.w d2,-[a7]
    move.l a3,-[a7]
    move.w d0,-[a7]
    move.l d1,-[a7]
    movea.l [a3],a0
    movea.l [ControlRecord::DEFINITION,a0],a0
    tst.l [a0]
    bne Loaded

    ; The handle without the variation in its first byte.
    move.l a0,-[a7]
    clr.b [a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    Loaded:
    bset #LOCKED_BIT,[a0]
    movea.l [a0],a0
    jsr [a0]
    move.l [a7]+,d0
    movea.l [a3],a0
    movea.l [ControlRecord::DEFINITION,a0],a0
    bclr #LOCKED_BIT,[a0]
    RestorePort:
    Trap SetPort
    Return:
    rts
.endproc

;; Erases a control, and has what was under it drawn again.
;; In: a3 = the control's handle
;; Keeps: d3-d7, a2-a7
.proc EraseControl
    bsr.w UseControlPort

    ; The new region's handle takes the place of A1, which is pushed only for the room.
    movem.l a1-a4,-[a7]
    Trap NewRgn
    movea.l [a7],a4
    moveq #ControlMessage::REGION,d0
    move.l a4,d1
    bclr #31,d1
    bsr CallControl
    Trap EraseRgn
    move.l a4,-[a7]
    Trap InvalRgn
    move.l a4,-[a7]
    Trap DisposRgn
    movem.l [a7]+,a2-a4
    bra CallControl::RestorePort
.endproc

;; Takes a control away and frees its memory: the DisposControl trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DisposControl
    move.l a3,-[a7]
    movea.l [8,a7],a3
    bsr EraseControl
    movea.l a3,a0
    movea.l [a3],a1
    movea.l [ControlRecord::WINDOW,a1],a1
    lea [WindowRecord::CONTROLS,a1],a1
    bsr.w UnlinkControl
    moveq #ControlMessage::DISPOSE,d0
    bsr.w CallControl
    movea.l a3,a0
    Trap DisposHandle
    bra ShowControl::Done
.endproc

;; Takes all of a window's controls away: the KillControls trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc KillControls
    move.l a3,-[a7]
    movea.l [8,a7],a3
    NextControl:
    move.l [WindowRecord::CONTROLS,a3],d0
    beq ShowControl::Done
    move.l d0,-[a7]
    Trap DisposControl
    bra NextControl
.endproc

;; Draws a control: the Draw1Control trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc Draw1Control
    move.l a3,-[a7]
    movea.l [8,a7],a3
    movea.l [a3],a0
    bra ShowControl::Draw
.endproc

;; Shows a control: the ShowControl trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc ShowControl
    move.l a3,-[a7]
    movea.l [8,a7],a3
    movea.l [a3],a0
    tst.b [ControlRecord::VISIBLE,a0]
    bne Done
    st [ControlRecord::VISIBLE,a0]
    Draw:
    moveq #0,d1
    bsr.w DrawPart
    Done:
    movea.l [a7]+,a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Hides a control: the HideControl trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc HideControl
    move.l a3,-[a7]
    movea.l [8,a7],a3
    movea.l [a3],a0
    tst.b [ControlRecord::VISIBLE,a0]
    beq ShowControl::Done
    bsr.w EraseControl
    movea.l [a3],a0
    clr.b [ControlRecord::VISIBLE,a0]
    bra ShowControl::Done
.endproc

;; Moves a control: the MoveControl trap.
;; In: 4(a7) = where its rectangle's top goes, a word, 6(a7) = where its left goes, a word, 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc MoveControl
    movem.l d3/a3,-[a7]
    movea.l [$0010,a7],a3
    movea.l [a3],a0
    move.b [ControlRecord::VISIBLE,a0],d3

    ; It is hidden meanwhile, if it is shown.
    move.l a3,-[a7]
    Trap HideControl
    movea.l [a3],a0
    addq.w #ControlRecord::RECTANGLE,a0
    move.w [$000C,a7],d0
    sub.w [a0],d0
    move.w [$000E,a7],d1
    sub.w [Rectangle::LEFT,a0],d1
    move.l a0,-[a7]
    move.w d1,-[a7]
    move.w d0,-[a7]
    Trap OffsetRect
    ShowAgain:
    tst.b d3
    beq Done
    move.l a3,-[a7]
    Trap ShowControl
    Done:
    movem.l [a7]+,d3/a3
    DropTwoLongs:
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Gets a control's reference value: the GetCRefCon trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter, (a7) = the value, a long that the caller has made room for
;; Keeps: d0, d2-d7, a2-a6
.proc GetCRefCon
    moveq #ControlRecord::REFERENCE,d1

    ;; Gets a long of the record.
    ;; In: d1 = where it is in the record, a word
    GetLong:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    movea.l [a1],a1
    move.l [0,a1,d1.w],[a7]
    jmp [a0]
.endproc

;; Sets a control's reference value: the SetCRefCon trap.
;; In: 4(a7) = the value, 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc SetCRefCon
    moveq #ControlRecord::REFERENCE,d1

    ;; Sets a long of the record.
    ;; In: d1 = where it is in the record, a word
    SetLong:
    movea.l [a7]+,a0
    move.l [a7]+,d0
    movea.l [a7]+,a1
    movea.l [a1],a1
    move.l d0,[0,a1,d1.w]
    jmp [a0]
.endproc

;; Gets the routine that a control has for <TrackControl>: the GetCtlAction trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter, (a7) = the routine's address (<ControlRecord::ACTION>), a long that the caller has
;;   made room for
;; Keeps: d0, d2-d7, a2-a6
.proc GetCtlAction
    moveq #ControlRecord::ACTION,d1
    bra GetCRefCon::GetLong
.endproc

;; Sets the routine that a control has for <TrackControl>: the SetCtlAction trap.
;; In: 4(a7) = the routine's address (<ControlRecord::ACTION>), 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc SetCtlAction
    moveq #ControlRecord::ACTION,d1
    bra SetCRefCon::SetLong
.endproc

;; Changes a control's size: the SizeControl trap.
;; In: 4(a7) = the new height, a word, 6(a7) = the new width, a word, 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SizeControl
    movem.l d3/a3,-[a7]
    movea.l [$0010,a7],a3
    movea.l [a3],a0
    move.b [ControlRecord::VISIBLE,a0],d3
    move.l a3,-[a7]
    Trap HideControl
    move.w [$000C,a7],d0
    move.w [$000E,a7],d1
    movea.l [a3],a0
    addq.w #ControlRecord::RECTANGLE,a0
    add.w [a0]+,d0
    add.w [a0]+,d1
    move.w d0,[a0]+
    move.w d1,[a0]+
    bra MoveControl::ShowAgain
.endproc

;; Draws a control's part as pressed, or the control as one that can't be used: the HiliteControl trap.
;; In: 4(a7) = the part, 0 for none, or <INACTIVE_CONTROL>, in a word's low half, 6(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc HiliteControl
    move.l a3,-[a7]
    movea.l [$000A,a7],a3
    movea.l [a3],a0
    moveq #0,d1
    moveq #0,d0
    move.b [4 + 4 + 1,a7],d1
    move.b [ControlRecord::HILITED,a0],d0
    cmp.b d0,d1
    beq Done

    ; Without a new part, the old one is drawn as it is now.
    move.b d1,[ControlRecord::HILITED,a0]
    bne Draw
    move.w d0,d1
    Draw:
    bsr.w DrawPart
    Done:
    movea.l [a7]+,a3
    DropSixBytes:
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Copies a control's title: the GetCTitle trap.
;; In: 4(a7) = where to put it, 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc GetCTitle
    move.l [a7]+,d0
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.l d0,-[a7]
    movea.l [a0],a0
    lea [ControlRecord::TITLE,a0],a0
    moveq #0,d0
    move.b [a0],d0
    addq.l #1,d0
    Trap BlockMove
    rts
.endproc

;; Changes a control's title: the SetCTitle trap.
;; In: 4(a7) = the new title, a string, 8(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetCTitle
    movem.l d3/a3-a4,-[a7]
    movea.l [$0014,a7],a3
    movea.l [a3],a0
    move.b [ControlRecord::VISIBLE,a0],d3

    ; It is hidden meanwhile, if it is shown.
    move.l a3,-[a7]
    Trap HideControl
    movea.l [$0010,a7],a4
    moveq #0,d0
    move.b [a4],d0
    move.l d0,-[a7]
    addi.w #EMPTY_CONTROL_BYTES,d0
    movea.l a3,a0
    Trap SetHandleSize
    move.l [a7]+,d0
    movea.l a4,a0
    movea.l [a3],a1
    lea [ControlRecord::TITLE,a1],a1
    addq.w #1,d0
    Trap BlockMove
    tst.b d3
    beq Done
    move.l a3,-[a7]
    Trap ShowControl
    Done:
    movem.l [a7]+,d3/a3-a4
    bra.w MoveControl::DropTwoLongs
.endproc

;; Gets a control's setting: the GetCtlValue trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter, (a7) = the setting, a word that the caller has made room for
;; Keeps: d1-d7, a2-a6
.proc GetCtlValue
    moveq #ControlRecord::VALUE,d0

    ;; Gets a word of the record.
    ;; In: d0 = where it is in the record, a word
    GetWord:
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    movea.l [a0],a0
    move.w [0,a0,d0.w],[a7]
    jmp [a1]
.endproc

;; Gets a control's least setting: the GetMinCtl trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter, (a7) = the setting, a word that the caller has made room for
;; Keeps: d1-d7, a2-a6
.proc GetMinCtl
    moveq #ControlRecord::LOWEST,d0
    bra GetCtlValue::GetWord
.endproc

;; Gets a control's greatest setting: the GetMaxCtl trap.
;; In: 4(a7) = the control's handle
;; Out: a7 = without the parameter, (a7) = the setting, a word that the caller has made room for
;; Keeps: d1-d7, a2-a6
.proc GetMaxCtl
    moveq #ControlRecord::HIGHEST,d0
    bra GetCtlValue::GetWord
.endproc

;; Changes a control's setting, and draws the part that shows it: the SetCtlValue trap.
;; In: 4(a7) = the setting, a word, 6(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetCtlValue
    moveq #ControlRecord::VALUE,d0

    ;; Changes the setting, the least or the greatest one.
    ;; In: d0 = where it is in the record, a word
    SetWord:
    move.l a3,-[a7]
    movea.l [$000A,a7],a3
    move.w [8,a7],d1
    movea.l [a3],a0
    cmp.w [0,a0,d0.w],d1
    beq Done
    move.w d1,[0,a0,d0.w]

    ; The setting stays between the least and the greatest.
    move.w [ControlRecord::VALUE,a0],d1
    cmp.w [ControlRecord::LOWEST,a0],d1
    bge NotBelow
    move.w [ControlRecord::LOWEST,a0],d1
    NotBelow:
    cmp.w [ControlRecord::HIGHEST,a0],d1
    ble NotAbove
    move.w [ControlRecord::HIGHEST,a0],d1
    NotAbove:
    move.w d1,[ControlRecord::VALUE,a0]
    move.w #VALUE_PART,d1
    bsr.w DrawPart
    Done:
    movea.l [a7]+,a3
    bra.w HiliteControl::DropSixBytes
.endproc

;; Changes a control's least setting: the SetMinCtl trap.
;; In: 4(a7) = the setting, a word, 6(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetMinCtl
    moveq #ControlRecord::LOWEST,d0
    bra SetCtlValue::SetWord
.endproc

;; Changes a control's greatest setting: the SetMaxCtl trap.
;; In: 4(a7) = the setting, a word, 6(a7) = the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetMaxCtl
    moveq #ControlRecord::HIGHEST,d0
    bra SetCtlValue::SetWord
.endproc

;; Finds which part of a control a point is in: the TestControl trap.
;; In: 4(a7) = the point, in the window's coordinates, 8(a7) = the control's handle
;; Out: a7 = without the parameters, (a7) = the part, or 0 for none, or if the control is hidden or has
;;   <INACTIVE_CONTROL>, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TestControl
    move.l a3,-[a7]
    movea.l [$000C,a7],a3
    movea.l [a3],a0
    clr.w [$0010,a7]
    move.b [ControlRecord::VISIBLE,a0],d1
    beq Done
    cmpi.b #INACTIVE_CONTROL,[ControlRecord::HILITED,a0]
    beq Done
    move.l [8,a7],d1
    moveq #ControlMessage::HIT,d0
    bsr.w CallControl
    move.w d0,[$0010,a7]
    Done:
    movea.l [a7]+,a3
    bra.w MoveControl::DropTwoLongs
.endproc

;; Drags a control's outline with the mouse while the button is held, and moves the control there: the DragControl trap.
;; In: 4(a7) = which way it goes, a word (<DragAxis>), 6(a7) = the address of the rectangle outside of which it isn't
;;   moved, 10(a7) = that of the one that the mouse is kept in, 14(a7) = where the button was pressed, a point, 18(a7) =
;;   the control's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc DragControl
    clr.w [ToolboxFlag].w

    ;; Drags the control, or the part that shows its value.
    ;; In: ToolboxFlag = 0 for the control, a word
    ;; Out: d1 = how far it was dragged, or 0: for a part down and then across, and for the control across and then down
    KeepFlag:
    link a6,#0
    movem.l d3-d4/a3-a4,-[a7]
    movem.l [DragControlCall::LIMIT,a6],d3-d4/a3
    bsr.w UseControlPort
    move.w [ToolboxFlag].w,d1
    moveq #ControlMessage::DRAG,d0
    bsr.w CallControl
    tst.w d0
    bne NotMoved

    ; The outline of the control or the part. The highest byte of the handle says which.
    jsr [PushRegion,pc]
    tst.w [ToolboxFlag].w
    sne [a7]
    move.l [a7],d1
    moveq #ControlMessage::REGION,d0
    bsr.w CallControl
    clr.b [a7]
    movea.l [a7]+,a4

    ; The first three parameters, and A5 for the result's room.
    movem.l d3-d4/a4-a5,-[a7]
    move.l [DragControlCall::SLOP,a6],-[a7]
    move.w [DragControlCall::AXIS,a6],-[a7]
    move.l [DragAction].w,-[a7]
    tst.w [ToolboxFlag].w
    bne Drag
    clr.l [a7]
    Drag:
    Trap DragTheRgn
    move.l a4,-[a7]
    Trap DisposRgn
    move.l [a7]+,d3
    beq Done
    cmpi.w #DRAGGED_AWAY,d3
    bne Dragged
    NotMoved:
    moveq #0,d3
    bra Done
    Dragged:
    tst.w [ToolboxFlag].w
    bne Done
    movea.l [a3],a0
    move.l [ControlRecord::RECTANGLE,a0],d0
    add.w d3,d0
    swap d0
    swap d3
    add.w d3,d0
    swap d0
    move.l a3,-[a7]
    move.l d0,-[a7]
    Trap MoveControl
    Done:
    Trap SetPort
    move.l d3,d1
    movem.l [a7]+,d3-d4/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #DragControlCall::CONTROL + 4 - DragControlCall::AXIS,a7
    jmp [a0]
.endproc

;; Makes the port of a control's window the one in use.
;; In: a3 = the control's handle
;; Out: (a7) = the port that was in use, a long that the caller hasn't made room for
;; Keeps: d0-d1, d3-d7, a2-a6
.proc UseControlPort
    move.l [a7]+,d2
    subq.w #4,a7
    move.l d2,-[a7]
    movem.l d0-d1,-[a7]

    ; The port goes where room was made under the return address.
    pea [$000C,a7]
    Trap GetPort
    movea.l [a3],a0
    move.l [ControlRecord::WINDOW,a0],-[a7]
    Trap SetPort
    movem.l [a7]+,d0-d1
    rts
.endproc

;; Follows the mouse in a control while the button is held, and calls a routine meanwhile, or drags the part that shows
;; the control's value: the TrackControl trap.
;; In: 4(a7) = the routine's address, 0 for none, or -1 for the control's (<ControlRecord::ACTION>), 8(a7) = where the
;;   button was pressed, a point in the window's coordinates, 12(a7) = the control's handle
;; Out: a7 = without the parameters, (a7) = the part that the button was let go in if that is the first one that the
;;   mouse was in, or the part that was dragged, or 0, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc TrackControl
    link a6,#TrackControlCall::LOCALS
    movem.l d3/a3,-[a7]
    movea.l [TrackControlCall::CONTROL,a6],a3
    move.l [TrackControlCall::START,a6],[TrackControlCall::MOUSE,a6]
    bsr UseControlPort

    ; D3 is the first part that the mouse was in, which is where the button was pressed unless that was in none.
    moveq #0,d3

    ; The control's handle and the part stay on the stack for <HiliteControl>.
    NextPlace:
    move.l a3,-[a7]
    clr.w -[a7]
    move.l a3,-[a7]
    move.l [TrackControlCall::MOUSE,a6],-[a7]
    Trap TestControl
    tst.w d3
    bne Compare
    move.w [a7],d3
    tst.b d3
    bpl PartKnown
    bra DragPart
    Compare:
    cmp.w [a7],d3
    beq PartKnown
    clr.w [a7]
    PartKnown:
    move.w [a7],[TrackControlCall::RESULT,a6]
    Trap HiliteControl
    move.l [TrackControlCall::ACTION,a6],d0
    beq RoutineDone
    btst #0,d0
    beq CallRoutine
    movea.l [a3],a0
    move.l [ControlRecord::ACTION,a0],d0
    beq RoutineDone
    btst #0,d0
    beq CallRoutine
    moveq #ControlMessage::TRACK,d0
    move.w [TrackControlCall::RESULT,a6],d1
    bsr.w CallControl
    bra RoutineDone

    ; A Pascal routine that gets the control and the part.
    CallRoutine:
    move.l a3,-[a7]
    move.w [TrackControlCall::RESULT,a6],-[a7]
    movea.l d0,a0
    jsr [a0]
    RoutineDone:
    pea [TrackControlCall::MOUSE,a6]
    Trap GetMouse
    clr.w -[a7]
    Trap WaitMouseUp
    tst.b [a7]+
    bne NextPlace
    move.l a3,-[a7]
    clr.w -[a7]
    Trap HiliteControl
    RestorePort:
    Trap SetPort
    movem.l [a7]+,d3/a3
    unlk a6
    movea.l [a7]+,a0
    adda.w #TrackControlCall::RESULT - TrackControlCall::ACTION,a7
    jmp [a0]
.endproc

;; Goes on for <TrackControl> with a part from 128 on: drags it, and sets the control's value by that.
;; In: a3 = the control's handle, (a7) = the part, a word, and then the control's handle, a6 = <TrackControlCall>'s
;;   frame
.proc DragPart
    move.w [a7]+,[TrackControlCall::RESULT,a6]

    ; The definition procedure says how the part can be dragged.
    addq.w #4,a7
    lea [TrackControlCall::PART_DRAG,a6],a0
    move.l [TrackControlCall::START,a6],[a0]
    move.l a0,d1
    moveq #ControlMessage::LIMITS,d0
    bsr.w CallControl
    st [ToolboxFlag].w
    move.l [TrackControlCall::ACTION,a6],d0
    btst #0,d0
    beq RoutineKnown
    movea.l [a3],a0
    move.l [ControlRecord::ACTION,a0],d0
    btst #0,d0
    beq RoutineKnown
    moveq #0,d0
    RoutineKnown:
    move.l d0,[DragAction].w
    move.l a3,-[a7]
    move.l [TrackControlCall::START,a6],-[a7]
    lea [TrackControlCall::PART_DRAG,a6],a0
    move.l a0,-[a7]
    pea [PartDrag::SLOP,a0]
    move.w [PartDrag::AXIS,a0],-[a7]
    bsr.w DragControl::KeepFlag
    tst.l d1
    beq NotMoved
    moveq #ControlMessage::POSITION,d0
    bsr.w CallControl
    bra TrackControl::RestorePort
    NotMoved:
    clr.w [TrackControlCall::RESULT,a6]
    bra TrackControl::RestorePort
.endproc

;; Draws those of a window's controls that a region touches: the UpdtControl trap.
;; In: 4(a7) = the region's handle, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc UpdtControl
    link a6,#DrawControlsCall::LOCALS
    movem.l d7/a3,-[a7]
    movea.l [DrawControlsCall::WINDOW,a6],a3

    ; D7 is how many bytes of parameters there are, and by that also which call it is.
    moveq #8,d7
    bra DrawControls::Draw
.endproc

;; Draws a window's controls: the DrawControls trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DrawControls
    link a6,#DrawControlsCall::LOCALS
    movem.l d7/a3,-[a7]
    movea.l [DrawControlsCall::REGION,a6],a3
    moveq #4,d7
    Draw:
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.l a3,-[a7]
    Trap SetPort
    pea [DrawControlsCall::PEN,a6]
    move.l [a7],-[a7]
    Trap GetPenState
    Trap PenNormal
    move.l [WindowRecord::CONTROLS,a3],d0
    beq Done
    NextControl:
    movea.l d0,a3
    cmpi.w #8,d7
    bne DrawThis
    subq.w #2,a7
    movea.l [a3],a0
    pea [ControlRecord::RECTANGLE,a0]
    move.l [DrawControlsCall::REGION,a6],-[a7]
    Trap RectInRgn
    tst.b [a7]+
    beq NotThis
    DrawThis:
    moveq #0,d1
    bsr.w DrawPart
    NotThis:
    movea.l [a3],a0
    move.l [a0],d0
    bne NextControl
    Done:
    Trap SetPenState
    Trap SetPort
    move.l d7,d0
    movem.l [a7]+,d7/a3
    unlk a6
    movea.l [a7]+,a0
    adda.l d0,a7
    jmp [a0]
.endproc

;; Takes a control out of a list.
;; In: a0 = the control's handle, a1 = the address of the handle that the list starts with
;; Out: d0 = 0, or -1 if the control isn't in the list
;; Keeps: d1-d7, a0-a7
.proc UnlinkControl
    movem.l d1/a2-a3,-[a7]
    moveq #-1,d0
    tst.l [a1]
    beq Done
    movea.l [a1],a2
    movea.l a1,a3
    bra Compare
    NextControl:
    movea.l [a2],a3
    movea.l [a3],a2
    move.l a2,d1
    beq Done
    Compare:
    cmpa.l a0,a2
    bne NextControl
    movea.l [a2],a2
    move.l [a2],[a3]
    moveq #0,d0
    Done:
    movem.l [a7]+,d1/a2-a3
    rts
.endproc

;; Finds which control of a window a point is in, and which part: the FindControl trap. Of controls that are over each
;; other, the one that was made first counts.
;; In: 4(a7) = where to put the control's handle, 0 for none, 8(a7) = the window (<WindowRecord>), 12(a7) = the point,
;;   in the window's coordinates
;; Out: a7 = without the parameters, (a7) = the part, or 0 for none, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc FindControl
    link a6,#FindControlCall::LOCALS
    movem.l d2-d3/a3,-[a7]
    lea [FindControlCall::CONTROL,a6],a0
    movea.l [a0]+,a1
    clr.l [a1]
    movea.l [a0]+,a3
    move.l [a0]+,d3
    clr.w [a0]

    ; The port in use goes where D2 is on the stack, as <TrackControl>'s end takes it from there.
    move.l a7,-[a7]
    Trap GetPort
    move.l a3,-[a7]
    Trap SetPort
    tst.b [WindowRecord::VISIBLE,a3]
    beq.w TrackControl::RestorePort
    clr.w -[a7]
    move.l d3,-[a7]
    pea [DrawingPort::RECTANGLE,a3]
    Trap PtInRect
    tst.b [a7]+
    beq.w TrackControl::RestorePort
    move.l [WindowRecord::CONTROLS,a3],d0
    beq.w TrackControl::RestorePort
    movea.l d0,a3
    NextControl:
    movea.l [a3],a0
    cmpi.b #INACTIVE_CONTROL,[ControlRecord::HILITED,a0]
    beq NotThis
    clr.w -[a7]
    move.l a3,-[a7]
    move.l d3,-[a7]
    Trap TestControl
    move.w [a7]+,d0
    bne Found
    NotThis:
    movea.l [a3],a0
    movea.l [a0],a3
    move.l a3,d0
    bne NextControl
    bra.w TrackControl::RestorePort
    Found:
    movea.l [FindControlCall::CONTROL,a6],a0
    move.l a3,[a0]
    move.w d0,[FindControlCall::PART,a6]
    bra NotThis
.endproc
