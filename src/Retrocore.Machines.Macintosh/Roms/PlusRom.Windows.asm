; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Window Manager ($411238-$412197 and $40B880-$40C853)
;;
;; The windows are a list from the front to the back (<WindowList>). Each is a <WindowRecord>, whose definition
;; procedure draws its frame and says which regions it covers (<CallWindow>). When a window changes, only what that
;; covers or uncovers is drawn: frames here, and what is in a window by its program, which gets an event for it
;; (<CheckUpdate>). The Window Manager draws in a <DrawingPort> of its own, the whole screen (<WMgrPort>), so its points
;; are the screen's.
;;
;; *Inside Macintosh* describes the calls: Volume III (INSIDEMAC3) lists them, and Volume IV (INSIDEMAC4) has those for
;; the zoom box.

;; What a window's definition procedure is asked to do. It gets the kind's variation, the window, the message and a
;; long.
.enum WindowMessage
    ;; To draw the frame. The long's low word is 0, or the part of the frame that is to be inverted.
    ;; Also: wDrawMsg (INSIDEMAC3)
    DRAW = 0
    ;; To say which part a point is in (<WindowHit>). The long is the point.
    ;; Also: wHitMsg (INSIDEMAC3)
    HIT = 1
    ;; To find <WindowRecord::STRUCTURE> and <WindowRecord::CONTENT>.
    ;; Also: wCalcRgnMsg (INSIDEMAC3)
    REGIONS = 2
    ;; To do what it has to for a new window.
    ;; Also: wInitMsg (INSIDEMAC3)
    MAKE = 3
    ;; To do what it has to when the window goes.
    ;; Also: wDisposeMsg (INSIDEMAC3)
    DISPOSE = 4
    ;; To draw the outline for a window whose size changes. The long is a rectangle's address.
    ;; Also: wGrowMsg (INSIDEMAC3)
    GROW = 5
    ;; To draw the size box.
    ;; Also: wGIconMsg (INSIDEMAC3)
    SIZE_BOX = 6
.endenum

;; What the definition procedure answers to <WindowMessage::HIT>.
.enum WindowHit
    ;; None of the others.
    ;; Also: wNoHit (INSIDEMAC3)
    NOTHING = 0
    ;; What the program draws in.
    ;; Also: wInContent (INSIDEMAC3)
    CONTENT = 1
    ;; What the window is dragged by.
    ;; Also: wInDrag (INSIDEMAC3)
    DRAG = 2
    ;; The size box.
    ;; Also: wInGrow (INSIDEMAC3)
    SIZE_BOX = 3
    ;; The close box.
    ;; Also: wInGoAway (INSIDEMAC3)
    CLOSE_BOX = 4
    ;; The zoom box of a window that has its large size.
    ;; Also: wInZoomIn (INSIDEMAC4)
    ZOOM_IN = 5
    ;; The zoom box of a window that hasn't.
    ;; Also: wInZoomOut (INSIDEMAC4)
    ZOOM_OUT = 6
.endenum

;; What <FindWindow> answers. From <WindowPart::DRAG> on, it is <WindowHit>'s part and 2.
.enum WindowPart
    ;; None of the others.
    ;; Also: inDesk (INSIDEMAC3)
    DESK = 0
    ;; The menu bar.
    ;; Also: inMenuBar (INSIDEMAC3)
    MENU_BAR = 1
    ;; Any part of a desk accessory's window.
    ;; Also: inSysWindow (INSIDEMAC3)
    DESK_ACCESSORY = 2
    ;; What a program draws in.
    ;; Also: inContent (INSIDEMAC3)
    CONTENT = 3
    ;; What the window is dragged by.
    ;; Also: inDrag (INSIDEMAC3)
    DRAG = 4
    ;; The size box.
    ;; Also: inGrow (INSIDEMAC3)
    SIZE_BOX = 5
    ;; The close box.
    ;; Also: inGoAway (INSIDEMAC3)
    CLOSE_BOX = 6
    ;; The zoom box of a window that has the program's size, and goes to the user's.
    ;; Also: inZoomIn (INSIDEMAC4)
    ZOOM_IN = 7
    ;; The zoom box of a window that has the user's size.
    ;; Also: inZoomOut (INSIDEMAC4)
    ZOOM_OUT = 8
.endenum

;; The number of the pattern resource for the desktop.
;; Also: deskPatID (INSIDEMAC3)
DESK_PATTERN = 16

;; How round the screen's corners are, <InitWindows>'s frame outside of them and the desktop's.
SCREEN_CORNER = 16

;; The thickness of the frame that <InitWindows> draws around the screen.
SCREEN_FRAME = 3

;; Of <NewWindowCall::DEFINITION>, the variation.
VARIATION = $0F

;; The parameters' bytes for <NewWindow>.
NEW_WINDOW_BYTES = 26

;; How the outline of what is dragged is drawn: each white point of the pattern inverts the screen's.
DRAG_MODE = Mode::PATTERN + Mode::XOR + Mode::NOT

;; How far under the menu bar a window's mouse point stays, at the least, while it is dragged.
DRAG_MARGIN = 4

;; The ticks that <DragTheRgn> waits between two moves.
DRAG_TICKS = 2

;; What <DragTheRgn> returns when the mouse was let go too far away: in both words.
DRAGGED_AWAY = $8000

;; Which way <DragTheRgn> moves the region.
.enum DragAxis
    ;; Both ways.
    ;; Also: noConstraint (INSIDEMAC3)
    BOTH = 0
    ;; Only across.
    ;; Also: hAxisOnly (INSIDEMAC3)
    ACROSS = 1
    ;; Only up and down.
    ;; Also: vAxisOnly (INSIDEMAC3)
    DOWN = 2
.endenum

;; The parameters of <CheckUpdate> and its frame, from A6.
.enum CheckUpdateCall
    ;; The port's clipping region, a handle to a copy.
    CLIP = -4
    LOCALS = -8
    ;; Where to put the event, an <EventRecord>.
    EVENT = 8
    ;; Whether there is one, a Boolean: a word, whose high byte says.
    RESULT = 12
.endenum

;; The parameters of <NewWindow>, from A6.
.enum NewWindowCall
    ;; The long for <WindowRecord::REFERENCE>.
    REFERENCE = 8
    ;; Whether it has a close box, a Boolean: a word, whose high byte says.
    GOES_AWAY = 12
    ;; The window that it goes behind, 0 for the last place, or -1 for the first.
    BEHIND = 14
    ;; 16 times the number of its definition procedure, and in the low four bits the variation: a word.
    DEFINITION = 18
    ;; Whether it is shown, a Boolean: a word, whose high byte says.
    VISIBLE = 20
    ;; The address of its title.
    TITLE = 22
    ;; The address of its content's rectangle, in the screen's coordinates.
    BOUNDS = 26
    ;; Where to put the record, or 0 to have it in the heap.
    RECORD = 30
    ;; The result: the window.
    RESULT = 34
.endenum

;; The parameters of <TrackBox> and its frame, from A6.
.enum TrackBoxCall
    ;; Where the mouse is, a point.
    MOUSE = -4
    LOCALS = -4
    ;; The box, one of <WindowPart>: a word.
    PART = 8
    ;; Where the mouse's button was pressed, a point.
    START = 10
    ;; The window.
    WINDOW = 14
    ;; Whether the button was let go in the box, a Boolean: a word, whose high byte says.
    RESULT = 18
.endenum

;; The parameters of <DragWindow> and its frame, from A6.
.enum DragWindowCall
    ;; Room for the keys that are down, as <GetKeys> writes them.
    KEYS = -36
    LOCALS = -36
    ;; The rectangle that the mouse is kept in.
    LIMIT = -16
    ;; The address of the rectangle that the program gives for it.
    BOUNDS = 8
    ;; Where the mouse's button was pressed, a point.
    START = 12
    ;; The window.
    WINDOW = 16
.endenum

;; The parameters of <DragTheRgn> and its frame, from A6.
.enum DragCall
    ;; The port's pen, a copy.
    PEN = -20
    LOCALS = -20
    ;; A routine to call while the button is down, or 0.
    ACTION = 8
    ;; One of <DragAxis>: a word.
    AXIS = 12
    ;; The address of the rectangle that the mouse may leave <DragCall::LIMIT> for: outside of it, nothing is moved.
    SLOP = 14
    ;; The address of the rectangle that the mouse's point is kept in.
    LIMIT = 18
    ;; Where the button was pressed, a point.
    START = 22
    ;; The region.
    REGION = 26
    ;; How far the region was dragged, a point, or <DRAGGED_AWAY> in both words.
    RESULT = 30
.endenum

;; The parameters of <GrowWindow> and its frame, from A6.
.enum GrowCall
    ;; The port's pen, a copy.
    PEN = -28
    LOCALS = -28
    ;; The content's rectangle with the new size, in the screen's coordinates.
    OUTLINE = -8
    ;; The address of a rectangle: at the top left the least height and width, and at the bottom right 1 more than the
    ;; greatest.
    LIMITS = 8
    ;; Where the mouse's button was pressed, a point.
    START = 12
    ;; The window.
    WINDOW = 16
    ;; The new height and width, or 0 if they stay.
    RESULT = 20
.endenum

;; Finds the part of a window that can be seen, its content less what is in front of it: the CalcVis trap.
;; In: 4(a7) = the window (<WindowRecord>), or 0
;; Out: a7 = without the parameter, DrawingPort::VISIBLE = the part, in the window's coordinates
;; Keeps: d3-d7, a2-a6
.proc CalcVis
    movem.l d4/a2-a3,-[a7]
    move.l [$0010,a7],d0
    beq Done
    movea.l d0,a2
    move.l [DrawingPort::VISIBLE,a2],d4
    tst.b [WindowRecord::VISIBLE,a2]
    bne Shown
    move.l d4,-[a7]
    Trap SetEmptyRgn
    Done:
    movem.l [a7]+,d4/a2-a3
    DropParameter:
    move.l [a7]+,[a7]
    Return:
    rts
    Shown:
    move.l [GrayRgn].w,-[a7]
    move.l [WindowRecord::CONTENT,a2],-[a7]
    move.l d4,-[a7]
    Trap SectRgn
    bsr SubtractFront

    ; From the screen's coordinates to the window's.
    move.l d4,-[a7]
    .if SE_ROM
    movea.l a2,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],-[a7]
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a2],-[a7]
    .endif
    Trap OfsetRgn
    bra Done
.endproc

;; Takes what windows cover out of a region.
;; In: d4 = the region's handle, in the screen's coordinates, a2 = the window whose place is where to stop, or 0 for all
;;   windows
;; Keeps: d3-d7, a2, a4-a7
.proc SubtractFront
    movea.l [WindowList].w,a3
    NextWindow:
    cmpa.l a2,a3
    beq CalcVis::Return
    tst.b [WindowRecord::VISIBLE,a3]
    beq NotShown
    move.l d4,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l d4,-[a7]
    Trap DiffRgn
    NotShown:
    movea.l [WindowRecord::NEXT,a3],a3
    bra NextWindow
.endproc

;; Finds the visible parts of a window and of those behind it that a region may touch: the CalcVBehind trap.
;; In: 4(a7) = the region's handle, in the screen's coordinates, 8(a7) = the first window (<WindowRecord>), or 0
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc CalcVBehind
    move.l a2,-[a7]
    move.l [$000C,a7],d0
    beq Done
    movea.l d0,a2
    Calculate:
    move.l a2,-[a7]
    bsr CalcVis
    NextWindow:
    movea.l [WindowRecord::NEXT,a2],a2
    move.l a2,d0
    beq Done
    tst.b [WindowRecord::VISIBLE,a2]
    beq NextWindow

    ; Only the rectangles around the content and the region are compared.
    subq.w #2,a7
    movea.l [WindowRecord::CONTENT,a2],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [$000E,a7],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    pea [ToolScratch].w
    Trap SectRect
    tst.b [a7]+
    beq NextWindow
    bra Calculate
    Done:
    movea.l [a7]+,a2
    bra.w DropTwoLongs
.endproc

;; Has the Window Manager's port draw only where no window in front of one is: the ClipAbove trap. What its clipping
;; region kept out before stays out too.
;; In: 4(a7) = the window (<WindowRecord>), or 0 for the desktop, which is behind all
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc ClipAbove
    movem.l d4/a2-a3,-[a7]
    movea.l [WMgrPort].w,a0
    move.l [DrawingPort::CLIP,a0],d4
    movea.l [$0010,a7],a2
    move.l d4,-[a7]
    move.l [GrayRgn].w,-[a7]
    move.l d4,-[a7]
    Trap SectRgn
    bsr SubtractFront
    movem.l [a7]+,d4/a2-a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws a window's frame where a region has been uncovered, and adds what the program has to draw there to the window's
;; update region: the PaintOne trap. The Window Manager's port is then the port in use.
;; In: 4(a7) = the region's handle, in the screen's coordinates, 8(a7) = the window (<WindowRecord>), or 0 for the
;;   desktop
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc PaintOne
    movem.l d3-d4/a2-a3,-[a7]
    movea.l [$0018,a7],a2
    .if SE_ROM
    bsr.w UseScreenClip
    .else
    bsr UseScreenClip
    .endif
    move.l a2,d0
    bne Window
    move.l [$0014,a7],-[a7]
    Trap SetClip
    .if SE_ROM
    bsr.w PaintDesk
    .else
    bsr PaintDesk
    .endif
    Done:
    movem.l [a7]+,d3-d4/a2-a3
    bra.w DropTwoLongs
    Window:
    tst.b [WindowRecord::VISIBLE,a2]
    beq Done

    ; What the region uncovers of the window, and then what of it no window in front covers.
    move.l [$0014,a7],-[a7]
    move.l [WindowRecord::STRUCTURE,a2],-[a7]
    move.l d3,-[a7]
    Trap SectRgn
    .if SE_ROM
    bsr.w StopIfEmpty
    .else
    bsr StopIfEmpty
    .endif
    move.l a2,-[a7]
    bsr ClipAbove
    bsr StopIfEmpty
    movea.l a2,a3
    bsr.w DrawWindowFrame
    bsr.w PushRegion
    movea.l [a7]+,a3

    ; Of that, the content is erased and noted.
    move.l [WindowRecord::CONTENT,a2],-[a7]
    move.l d3,-[a7]
    move.l a3,-[a7]
    Trap SectRgn
    tst.b [PaintWhite].w
    beq Erased
    move.l a3,-[a7]
    Trap EraseRgn
    Erased:
    tst.b [SaveUpdate].w
    beq Noted
    move.l [WindowRecord::UPDATE,a2],-[a7]
    move.l a3,-[a7]
    move.l [WindowRecord::UPDATE,a2],-[a7]
    Trap UnionRgn
    Noted:
    move.l a3,-[a7]
    Trap DisposRgn
    bra Done
.endproc

;; Makes the Window Manager's port the one in use, and gets its clipping region.
;; Out: a3 = the Window Manager's port, d3 = the handle of its clipping region, d4 = the port that was in use
;; Keeps: d2, d5-d7, a1-a2, a4-a7
.proc UseScreenClip
    bsr.w UseScreenPort
    movea.l [WMgrPort].w,a3
    move.l [DrawingPort::CLIP,a3],d3
    rts
.endproc

;; Returns to <PaintOne>'s end, and not to its caller, if a region is empty.
;; In: d3 = the region's handle
;; Out: a7 = without the return address, if the region is empty
;; Keeps: d3-d7, a2-a6
.proc StopIfEmpty
    subq.w #2,a7
    move.l d3,-[a7]
    Trap EmptyRgn
    tst.b [a7]+
    bne Empty
    rts
    Empty:
    addq.w #4,a7
    bra PaintOne::Done
.endproc

;; Draws the desktop where the Window Manager's port allows it and no window is, by <DeskHook>'s routine if there is
;; one. That one gets a 0 in D0.
;; In: a3 = the Window Manager's port
.proc PaintDesk
    clr.l -[a7]
    Trap ClipAbove
    move.l [DeskHook].w,d0
    beq Pattern
    movea.l d0,a0
    moveq #0,d0
    jmp [a0]
    Pattern:
    pea [DrawingPort::RECTANGLE,a3]
    pea [DeskPattern].w
    Trap FillRect
    rts
.endproc

;; Draws the frames of a window and of those behind it, and the desktop, where a region has been uncovered, and adds
;; what the programs have to draw to the windows' update regions: the PaintBehind trap. The Window Manager's port is
;; then the port in use.
;; In: 4(a7) = the region's handle, in the screen's coordinates, 8(a7) = the first window (<WindowRecord>), or 0 for
;;   only the desktop
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc PaintBehind
    movem.l d3-d4/a2-a3,-[a7]
    bsr UseScreenClip
    move.l [$0014,a7],-[a7]
    move.l d3,-[a7]
    Trap CopyRgn
    bsr PushRegion
    move.l [a7]+,d4
    movea.l [$0018,a7],a2

    ; D4 gets the part of the region that no window in front covers. The desktop is drawn there.
    move.l a2,-[a7]
    Trap ClipAbove
    move.l d3,-[a7]
    move.l d4,-[a7]
    Trap CopyRgn
    bsr PaintDesk

    ; <PaintDesk> has left the desktop's part in the clipping region. The rest is what windows cover, and is erased at
    ; once instead of by <PaintOne>.
    move.l d4,-[a7]
    move.l d3,-[a7]
    move.l d4,-[a7]
    Trap DiffRgn
    pea [DrawingPort::RECTANGLE,a3]
    Trap ClipRect
    move.l d4,-[a7]
    Trap EraseRgn
    move.l d4,-[a7]
    Trap DisposRgn
    clr.w [PaintWhite].w
    NextWindow:
    move.l a2,d0
    beq Done
    tst.b [WindowRecord::VISIBLE,a2]
    beq NotShown
    move.l a2,-[a7]
    move.l [$0018,a7],-[a7]
    Trap PaintOne
    NotShown:
    movea.l [WindowRecord::NEXT,a2],a2
    bra NextWindow
    Done:
    st [PaintWhite].w
    movem.l [a7]+,d3-d4/a2-a3
    bra.w DropTwoLongs
.endproc

;; Makes an empty region.
;; Out: (a7) = its handle, a long that the caller hasn't made room for
;; Keeps: d3-d7, a2-a6
.proc PushRegion
    subq.w #4,a7
    Trap NewRgn
    movea.l [4,a7],a0
    move.l [a7]+,[a7]
    jmp [a0]
.endproc

;; Keeps copies of a window's structure and content regions, in <OldStructure> and <OldContent>, for <DrawNew>: the
;; SaveOld trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc SaveOld
    movem.l d3-d4/a2,-[a7]
    bsr PushRegion
    move.l [a7]+,d3
    bsr PushRegion
    move.l [a7]+,d4
    movea.l [$0010,a7],a2
    move.l [WindowRecord::STRUCTURE,a2],-[a7]
    move.l d3,-[a7]
    Trap CopyRgn
    move.l [WindowRecord::CONTENT,a2],-[a7]
    move.l d4,-[a7]
    Trap CopyRgn
    movem.l d3-d4,[OldStructure].w
    movem.l [a7]+,d3-d4/a2
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws what a window's change since <SaveOld> has covered and uncovered, and frees the copies: the DrawNew trap. The
;; Window Manager's port is then the port in use.
;; In: 4(a7) = whether the window's program has to draw what is new, a word whose high byte isn't 0 if so, 6(a7) = the
;;   window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc DrawNew
    movem.l d3-d4/a2,-[a7]
    movea.l [$0012,a7],a2
    movem.l [OldStructure].w,d3-d4
    tst.b [WindowRecord::VISIBLE,a2]
    beq Hidden

    ; What is in just one of the old region and the new one has changed.
    move.l [WindowRecord::STRUCTURE,a2],-[a7]
    move.l d3,-[a7]
    move.l d3,-[a7]
    Trap XorRgn
    move.l [WindowRecord::CONTENT,a2],-[a7]
    move.l d4,-[a7]
    move.l d4,-[a7]
    Trap XorRgn
    Hidden:
    move.l d4,-[a7]
    move.l d3,-[a7]
    move.l d3,-[a7]
    Trap UnionRgn
    move.b [$0010,a7],[SaveUpdate].w
    move.l a2,-[a7]
    move.l d3,-[a7]
    Trap PaintOne
    st [SaveUpdate].w
    move.l [WindowRecord::NEXT,a2],-[a7]
    move.l d3,-[a7]
    Trap PaintBehind
    move.l a2,-[a7]
    move.l d3,-[a7]
    Trap CalcVBehind
    move.l d3,-[a7]
    Trap DisposRgn
    move.l d4,-[a7]
    Trap DisposRgn
    movem.l [a7]+,d3-d4/a2
    DropSixBytes:
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Shows or hides a window, and keeps its place in the list: the ShowHide trap.
;; In: 4(a7) = whether to show it, a word whose high byte is 1 or 0, 6(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc ShowHide
    movem.l d3-d4/a1/a3,-[a7]
    movea.l [$0016,a7],a3
    move.b [$0014,a7],d3
    move.b [WindowRecord::VISIBLE,a3],d0
    eor.b d3,d0
    lsr.w #1,d0
    bcc Done
    bsr UseScreenPort
    move.l a3,-[a7]
    Trap SaveOld
    move.b d3,[WindowRecord::VISIBLE,a3]
    bsr.w FindRegions
    move.l a3,-[a7]
    st -[a7]
    Trap DrawNew
    bsr RestorePort
    Done:
    movem.l [a7]+,d3-d4/a1/a3
    bra DrawNew::DropSixBytes
.endproc

;; Makes the Window Manager's port the one in use.
;; Out: d4 = the port that was in use, a0 = the address of the variable that has the port in use
;; Keeps: d0-d3, d5-d7, a1-a7
.proc UseScreenPort
    movea.l [a5],a0
    move.l [a0],d4
    move.l [WMgrPort].w,[a0]
    rts
.endproc

;; Makes the port in use the one that was before <UseScreenPort>.
;; In: d4 = the port
;; Keeps: d2-d7, a2-a7
.proc RestorePort
    move.l d4,-[a7]
    Trap SetPort
    rts
.endproc

;; Gets the Window Manager's port: the GetWMgrPort trap.
;; In: 4(a7) = where to put its address
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a2-a6
.proc GetWMgrPort
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.l [WMgrPort].w,[a0]
    jmp [a1]
.endproc
.if SE_ROM

;; Gets the port in colors for the whole screen, as the GetCWMgrPort trap does in a ROM that has colors. The Macintosh
;; SE's has no such trap or port, and nothing calls this.
;; In: 4(a7) = where to write <WMgrCPort>
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a2-a6
.proc GetCWMgrPort
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.l [WMgrCPort].w,[a0]
    jmp [a1]
.endproc
.endif

;; Finds the first window that has to be drawn again and makes an event for it: the CheckUpdate trap. Windows that show
;; a picture (<WindowRecord::PICTURE>) are drawn here instead.
;; In: 4(a7) = the event (<EventRecord>), of which this sets the first two fields
;; Out: a7 = without the parameter, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if there is one
;; Keeps: d3-d7, a2-a6
.proc CheckUpdate
    link a6,#CheckUpdateCall::LOCALS
    move.l a3,-[a7]
    clr.w [CheckUpdateCall::RESULT,a6]
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.l [WindowList].w,d0
    beq Done
    NextWindow:
    movea.l d0,a3
    tst.b [WindowRecord::VISIBLE,a3]
    beq Unchanged
    subq.w #2,a7
    move.l [WindowRecord::UPDATE,a3],-[a7]
    Trap EmptyRgn
    tst.b [a7]+
    bne Unchanged
    tst.l [WindowRecord::PICTURE,a3]
    beq MakeEvent

    ; Draws its picture, with the port's clipping region changed to the port's rectangle meanwhile.
    move.l a3,-[a7]
    Trap SetPort
    subq.w #4,a7
    Trap NewRgn
    move.l [a7],[CheckUpdateCall::CLIP,a6]
    Trap GetClip
    move.l [DrawingPort::CLIP,a3],-[a7]
    pea [DrawingPort::RECTANGLE,a3]
    Trap RectRgn
    move.l a3,-[a7]
    Trap BeginUpdate
    movea.l [WindowRecord::PICTURE,a3],a0
    move.l a0,-[a7]
    movea.l [a0],a0
    pea [Picture::FRAME,a0]
    Trap DrawPicture
    move.l a3,-[a7]
    Trap EndUpdate
    move.l [CheckUpdateCall::CLIP,a6],-[a7]
    move.l [a7],-[a7]
    Trap SetClip
    Trap DisposRgn
    Unchanged:
    move.l [WindowRecord::NEXT,a3],d0
    bne NextWindow
    Done:
    Trap SetPort
    movea.l [a7]+,a3
    unlk a6
    move.l [a7]+,[a7]
    rts
    MakeEvent:
    movea.l [CheckUpdateCall::EVENT,a6],a0
    move.w #WINDOW_UPDATE,[a0]+
    move.l a3,[a0]
    addq.b #1,[CheckUpdateCall::RESULT,a6]
    bra Done
.endproc

;; Makes a drawing port in the heap, and makes it the port in use.
;; Out: a3 = the port (<DrawingPort>)
;; Keeps: d3-d7, a2, a4-a7
.proc MakePort
    moveq #DRAWING_PORT_BYTES,d0

    ;; Does so for a record that starts with a port.
    ;; In: d0 = the record's bytes
    Allocate:
    Trap NewPtr

    ;; Does so for a record that there is room for.
    ;; In: a0 = the record
    Open:
    movea.l a0,a3
    move.l a0,-[a7]
    Trap OpenPort
    rts
.endproc

;; Sets up the Window Manager, and draws the desktop and an empty menu bar: the InitWindows trap.
;; Keeps: d3-d7, a2-a6
.proc InitWindows
    .if SE_ROM
    link a6,#-16 ; for nothing here
    .endif
    movem.l d3-d5/a3-a4,-[a7]

    ; Nothing is left of a system error's alert or of the alarm.
    moveq #7,d0
    bset d0,[AlertUncovered].w
    bset d0,[AlarmState].w
    clr.b [NoWindows].w
    move.l [MinusOne].w,[SaveUpdate].w

    ; The desktop's pattern.
    subq.w #4,a7
    move.w #DESK_PATTERN,-[a7]
    Trap GetPattern
    movea.l [a7]+,a0
    movea.l [a0],a0
    move.l [a0]+,[DeskPattern].w
    move.l [a0],[DeskPattern + 4].w
    bsr MakePort
    move.l a3,[WMgrPort].w
    lea [DrawingPort::RECTANGLE,a3],a0

    ; The port's rectangle is pushed twice for later. A black frame just outside of the screen rounds its corners.
    move.l a0,-[a7]
    move.l a0,-[a7]
    lea [Scratch8].w,a4
    movea.l a4,a1
    move.l [a0]+,[a1]+
    move.l [a0],[a1]
    move.l a4,-[a7]
    move.l #-SCREEN_FRAME << 16 | -SCREEN_FRAME & $FFFF,-[a7]
    Trap InsetRect
    move.l #SCREEN_FRAME << 16 | SCREEN_FRAME,-[a7]
    Trap PenSize
    move.l a4,-[a7]
    move.l #SCREEN_CORNER + 2 * SCREEN_FRAME << 16 | SCREEN_CORNER + 2 * SCREEN_FRAME,-[a7]
    Trap FrameRoundRect
    Trap PenNormal
    .if SE_ROM
    Trap InitMenus
    .endif
    jsr [MeasureMenuBar,pc]
    jsr [EraseMenuBar,pc]

    ; The desktop's region: the screen with round corners, less the menu bar.
    bsr.w PushRegion
    move.l [a7]+,d5
    move.l d5,[GrayRgn].w
    Trap HidePen
    Trap OpenRgn
    move.l #SCREEN_CORNER << 16 | SCREEN_CORNER,-[a7]
    Trap FrameRoundRect
    move.l d5,-[a7]
    Trap CloseRgn
    Trap ShowPen
    move.l d5,-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l d5,-[a7]
    Trap DiffRgn
    move.l d5,-[a7]
    Trap SetClip
    pea [DeskPattern].w
    Trap FillRect
    Trap ShowCursor
    clr.l [WindowList].w
    bsr.w PushRegion
    move.l [a7]+,[SaveVisRgn].w
    clr.l [GhostWindow].w
    lea [CurActivate].w,a0
    clr.l [a0]+
    clr.l [a0]+
    movem.l [a7]+,d3-d5/a3-a4
    .if SE_ROM
    unlk a6
    .endif
    rts
.endproc

;; Makes the port in the record that the caller of <NewWindow> gives.
;; In: d0 = the record's address
.proc UseRecord
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    bsr.w MakePort::Open
    bra NewWindow::Fill
.endproc

;; Makes a window and shows it: the NewWindow trap.
;; In: 4(a7) = the parameters, <NEW_WINDOW_BYTES> bytes (<NewWindowCall>)
;; Out: a7 = without the parameters, (a7) = the window (<WindowRecord>), a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc NewWindow
    link a6,#0
    movem.l d3-d5/a2-a4,-[a7]
    bsr.w UseScreenPort
    move.l [NewWindowCall::RECORD,a6],d0
    bne UseRecord
    moveq #0,d0
    move.w #WINDOW_RECORD_BYTES,d0
    bsr.w MakePort::Allocate
    Fill:
    move.l a3,[NewWindowCall::RESULT,a6]
    move.w #APPLICATION_FONT,[DrawingPort::FONT,a3]

    ; The port gets the content's place and size.
    movea.l [NewWindowCall::BOUNDS,a6],a2
    move.l [a2],-[a7]
    Trap MovePortTo
    subq.w #4,a7
    move.l [Rectangle::BOTTOM,a2],-[a7]
    move.l [a2],-[a7]
    bsr.w DeltaPoint
    Trap PortSize
    move.l [WMgrPort].w,-[a7]
    Trap SetPort

    ; The rest of the record, field by field.
    lea [WindowRecord::KIND,a3],a2
    move.w #PROGRAM_WINDOW,[a2]+
    tst.b [NewWindowCall::VISIBLE,a6]
    sne [a2]+
    clr.b [a2]+
    tst.b [NewWindowCall::GOES_AWAY,a6]
    sne [a2]+
    clr.b [a2]+

    ; <WindowRecord::STRUCTURE>, <WindowRecord::CONTENT> and <WindowRecord::UPDATE>.
    moveq #2,d3
    NextRegion:
    bsr.w PushRegion
    move.l [a7]+,[a2]+
    dbf d3,NextRegion

    ; The definition procedure, or number 0 if there is none of that number.
    move.w [NewWindowCall::DEFINITION,a6],d3
    lsr.w #4,d3
    GetDefinition:
    subq.w #4,a7
    move.l #WINDOW_RESOURCE,-[a7]
    move.w d3,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    moveq #0,d3
    move.l [a7]+,[a2]
    beq GetDefinition
    moveq #VARIATION,d3
    and.w [NewWindowCall::DEFINITION,a6],d3
    move.b d3,[a2]
    addq.w #4,a2
    clr.l [a2]+

    ; The title and its width.
    move.l [NewWindowCall::TITLE,a6],d3
    clr.l -[a7]
    move.l d3,-[a7]
    Trap NewString
    move.l [a7]+,[a2]+
    clr.w -[a7]
    move.l d3,-[a7]
    Trap StringWidth
    move.w [a7]+,[a2]+

    ; <WindowRecord::CONTROLS>, <WindowRecord::NEXT> and <WindowRecord::PICTURE>.
    clr.l [a2]+
    clr.l [a2]+
    clr.l [a2]+
    move.l [NewWindowCall::REFERENCE,a6],[a2]+
    moveq #WindowMessage::MAKE,d0
    bsr.w CallWindow
    bsr.w FindRegions

    ; Its place. An address is even, so -1 is the only odd one.
    move.l [NewWindowCall::BEHIND,a6],d5
    btst #0,d5
    bne InFront
    tst.l [WindowList].w
    beq InFront
    move.l a3,-[a7]
    move.l d5,-[a7]
    bsr.w LinkWindow
    Linked:
    move.l a3,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap PaintOne
    move.l a3,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap CalcVBehind
    bsr.w RestorePort
    movem.l [a7]+,d3-d5/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #NEW_WINDOW_BYTES,a7
    jmp [a0]
    InFront:
    tst.b [WindowRecord::VISIBLE,a3]
    beq LinkFirst
    subq.w #4,a7
    Trap FrontWindow
    move.l [a7]+,d0
    beq Activate
    bsr.w DeactivateWindow
    Activate:
    move.b #1,[WindowRecord::HILITED,a3]
    move.l a3,[CurActivate].w
    LinkFirst:
    move.l [WindowList].w,[WindowRecord::NEXT,a3]
    move.l a3,[WindowList].w
    bra Linked
.endproc

;; Has <FindActivation> make no more events for a window that goes.
;; In: a3 = the window (<WindowRecord>)
;; Keeps: d2-d7, a1-a7
.proc CancelActivation
    lea [CurActivate].w,a0
    move.l a3,d0
    bsr Cancel
    addq.w #4,a0
    Cancel:
    move.l [a0],d1
    eor.l d0,d1
    and.l [Lo3Bytes].w,d1
    bne Other
    bset #7,[a0]
    Other:
    rts
.endproc

;; Takes a window away and frees what it uses, but not its record: the CloseWindow trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CloseWindow
    movem.l d3-d4/a3,-[a7]
    movea.l [$0010,a7],a3
    bsr.w UseScreenPort
    bsr CancelActivation

    ; The front window is pushed, to compare it later.
    subq.w #4,a7
    Trap FrontWindow
    move.l a3,-[a7]
    Trap KillControls
    moveq #WindowMessage::DISPOSE,d0
    bsr.w CallWindow
    move.l a3,-[a7]
    clr.w -[a7]
    Trap ShowHide
    move.l a3,-[a7]
    bsr.w UnlinkWindow
    movea.l [WindowRecord::TITLE,a3],a0
    Trap DisposHandle
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap DisposRgn
    move.l [WindowRecord::CONTENT,a3],-[a7]
    Trap DisposRgn
    move.l [WindowRecord::UPDATE,a3],-[a7]
    Trap DisposRgn
    move.l a3,-[a7]
    Trap ClosePort
    move.l [WindowRecord::PICTURE,a3],d0
    beq PictureFreed
    move.l d0,-[a7]
    Trap KillPicture
    PictureFreed:
    cmpa.l [a7]+,a3
    bne Activated

    ; It was the front window. The next one is activated.
    move.w [WindowRecord::KIND,a3],[DeactivatedKind].w
    subq.w #4,a7
    Trap FrontWindow
    bsr.w SelectWindow::Activate

    ; If the port in use was the window's own, the Window Manager's port stays in use.
    Activated:
    cmpa.l d4,a3
    beq Done
    bsr.w RestorePort
    Done:
    movem.l [a7]+,d3-d4/a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws a window as not active, and notes that its program has to get an event for that, unless one is noted already.
;; In: d0 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc DeactivateWindow
    move.l d0,-[a7]
    move.l d0,-[a7]
    clr.w -[a7]
    Trap HiliteWindow
    move.l [a7]+,d0
    tst.l [CurDeactive].w
    bgt Done
    movea.l d0,a0
    move.w [WindowRecord::KIND,a0],[DeactivatedKind].w
    move.l d0,[CurDeactive].w
    Done:
    rts
.endproc

;; Takes a window away and frees what it uses and its record: the DisposWindow trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DisposWindow
    move.l [4,a7],-[a7]
    Trap CloseWindow
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposPtr
    jmp [a1]
.endproc

;; Shows a window: the ShowWindow trap. If all in front of it are hidden, it becomes the active one.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc ShowWindow
    movea.l [WindowList].w,a0
    NextWindow:
    tst.b [WindowRecord::VISIBLE,a0]
    bne Show
    cmpa.l [4,a7],a0
    beq InFront
    movea.l [WindowRecord::NEXT,a0],a0
    move.l a0,d0
    bne NextWindow
    Show:
    movea.l [a7]+,a1
    move.b #1,-[a7]
    Trap ShowHide
    jmp [a1]
    InFront:
    move.l a0,-[a7]
    Trap SelectWindow
    bra Show
.endproc

;; Hides a window: the HideWindow trap. If it was the front one, the next becomes the active one.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc HideWindow
    subq.w #4,a7
    Trap FrontWindow
    move.l [8,a7],-[a7]
    clr.w -[a7]
    Trap ShowHide
    move.l [a7]+,d0
    cmp.l [4,a7],d0
    bne Done
    bsr DeactivateWindow
    subq.w #4,a7
    Trap FrontWindow
    move.l [a7],[CurActivate].w
    beq NoOther
    Trap SelectWindow
    Done:
    move.l [a7]+,[a7]
    rts
    NoOther:
    addq.w #4,a7
    bra Done
.endproc

;; Gets a window's reference value: the GetWRefCon trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter, (a7) = the value, a long that the caller has made room for
;; Keeps: d0, d2-d7, a2-a6
.proc GetWRefCon
    move.w #WindowRecord::REFERENCE,d1

    ;; Gets a long of the record.
    ;; In: d1 = where it is in the record, a word
    GetLong:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l [0,a1,d1.w],[a7]
    jmp [a0]
.endproc

;; Sets a window's reference value: the SetWRefCon trap.
;; In: 4(a7) = the value, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc SetWRefCon
    move.w #WindowRecord::REFERENCE,d1

    ;; Sets a long of the record.
    ;; In: d1 = where it is in the record, a word
    SetLong:
    movea.l [a7]+,a0
    move.l [a7]+,d0
    movea.l [a7]+,a1
    move.l d0,[0,a1,d1.w]
    jmp [a0]
.endproc

;; Sets the picture that a window shows: the SetWindowPic trap.
;; In: 4(a7) = the picture's handle, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc SetWindowPic
    move.w #WindowRecord::PICTURE,d1
    bra SetWRefCon::SetLong
.endproc

;; Gets the picture that a window shows: the GetWindowPic trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter, (a7) = the picture's handle, a long that the caller has made room for
;; Keeps: d0, d2-d7, a2-a6
.proc GetWindowPic
    move.w #WindowRecord::PICTURE,d1
    bra GetWRefCon::GetLong
.endproc

;; Copies a window's title: the GetWTitle trap.
;; In: 4(a7) = where to put it, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc GetWTitle
    movem.l [a7]+,d1/a0-a1
    movea.l [WindowRecord::TITLE,a1],a1
    movea.l [a1],a1
    moveq #0,d0
    move.b [a1],d0
    NextByte:
    move.b [a1]+,[a0]+
    dbf d0,NextByte
    movea.l d1,a0
    jmp [a0]
.endproc

;; Changes a window's title and draws its frame again: the SetWTitle trap.
;; In: 4(a7) = the new title's address, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetWTitle
    movem.l d3-d5/a2-a3,-[a7]
    move.l [$0018,a7],d5
    movea.l [$001C,a7],a3
    bsr.w UseScreenPort

    ; A copy of the structure region as it was.
    movea.l [WindowRecord::STRUCTURE,a3],a0
    Trap HandToHand
    move.l a0,d3
    move.l [WindowRecord::TITLE,a3],d0
    beq Drawn
    move.l d0,-[a7]
    move.l d5,-[a7]
    Trap SetString
    subq.w #2,a7
    move.l d5,-[a7]
    Trap StringWidth
    move.w [a7]+,[WindowRecord::TITLE_WIDTH,a3]
    bsr.w FindRegions
    clr.w -[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l d3,-[a7]
    Trap EqualRgn
    move.w [a7]+,d0
    beq OtherShape

    ; The title doesn't change what the window covers.
    bsr SubtractContent
    move.l a3,-[a7]
    move.l d3,-[a7]
    Trap PaintOne
    bra Drawn
    OtherShape:
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l d3,-[a7]
    move.l d3,-[a7]
    Trap UnionRgn
    bsr SubtractContent
    move.l a3,-[a7]
    move.l d3,-[a7]
    Trap PaintBehind
    move.l a3,-[a7]
    move.l d3,-[a7]
    Trap CalcVBehind
    Drawn:
    move.l d3,-[a7]
    Trap DisposRgn
    bsr.w RestorePort
    movem.l [a7]+,d3-d5/a2-a3
    Return:
    bra.w DropTwoLongs
.endproc

;; Takes a window's content out of a region.
;; In: d3 = the region's handle, a3 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc SubtractContent
    move.l d3,-[a7]
    move.l [WindowRecord::CONTENT,a3],-[a7]
    move.l d3,-[a7]
    Trap DiffRgn
    rts
.endproc

;; Subtracts a point from another: the DeltaPoint trap.
;; In: 4(a7) = the point to subtract, 8(a7) = the one to subtract it from
;; Out: a7 = without the parameters, (a7) = the difference, down and then across, a long that the caller has made room
;;   for
;; Keeps: d1-d7, a1-a6
.proc DeltaPoint
    move.w [8 + Point::DOWN,a7],d0
    sub.w [4 + Point::DOWN,a7],d0
    move.w d0,[$0C + Point::DOWN,a7]
    move.w [8 + Point::ACROSS,a7],d0
    sub.w [4 + Point::ACROSS,a7],d0
    move.w d0,[$0C + Point::ACROSS,a7]
    bra SetWTitle::Return
.endproc

;; Moves a window's regions and its port's coordinates to a new place, without drawing.
;; In: a3 = the window (<WindowRecord>), a4 = the handle of its structure region, d0 = where its content's top left
;;   goes, a point of the screen
;; Out: d3 = how far that is, down and then across
;; Keeps: d4-d7, a2-a7
.proc OffsetWindow
    ; Where the content's top left is now, and from there how far to go.
    move.l a4,-[a7]
    subq.w #4,a7
    move.l d0,-[a7]
    subq.w #4,a7
    move.l [DrawingPort::RECTANGLE,a3],-[a7]
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],-[a7]
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    .endif
    bsr DeltaPoint
    bsr DeltaPoint
    move.l [a7],d3
    Trap OfsetRgn
    move.l [WindowRecord::CONTENT,a3],-[a7]
    move.l d3,-[a7]
    Trap OfsetRgn
    move.l [WindowRecord::UPDATE,a3],-[a7]
    move.l d3,-[a7]
    Trap OfsetRgn

    ; The port's image goes the other way.
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    pea [BitMap::BOUNDS,a0]
    .else
    pea [DrawingPort::BITS + BitMap::BOUNDS,a3]
    .endif
    move.l d3,-[a7]
    bsr.w NegatePoint
    Trap OffsetRect
    rts
.endproc

;; Moves a window: the MoveWindow trap. What can be seen of it is copied on the screen, and only the rest is drawn
;; again.
;; In: 4(a7) = whether to make it the active one, a word whose high byte isn't 0 if so, 6(a7) = where its content's top
;;   left goes, a point of the screen, 10(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc MoveWindow
    movem.l d3-d6/a3-a4,-[a7]
    bsr.w UseScreenPort
    movea.l [$0022,a7],a3
    bsr.w ClipToDesk

    ; D5 gets the part that can be seen, and D6 where the window was.
    bsr.w PushRegion
    move.l [a7]+,d5
    movea.l [WindowRecord::STRUCTURE,a3],a4
    move.l a4,-[a7]
    movea.l [WMgrPort].w,a0
    move.l [DrawingPort::CLIP,a0],-[a7]
    move.l d5,-[a7]
    Trap SectRgn
    movea.l a4,a0
    Trap HandToHand
    move.l a0,d6
    move.l [$001E,a7],d0
    bsr OffsetWindow

    ; The part goes along, and over other windows if the window comes to the front.
    move.l d5,-[a7]
    move.l d3,-[a7]
    Trap OfsetRgn
    tst.b [$001C,a7]
    beq CopyImage
    move.l [GrayRgn].w,-[a7]
    Trap SetClip
    CopyImage:
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::BITS,a0]
    move.l [a7],-[a7]
    movea.l d6,a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [a4],a0
    pea [Region::BOX,a0]
    clr.w -[a7]
    move.l d5,-[a7]
    Trap CopyBits

    ; What of the window hasn't been copied, and what it has uncovered behind it.
    move.l a4,-[a7]
    move.l d5,-[a7]
    move.l d5,-[a7]
    Trap DiffRgn
    move.l [WindowRecord::NEXT,a3],-[a7]
    move.l d6,-[a7]
    Trap PaintBehind
    tst.b [$001C,a7]
    beq Activated

    ; It becomes the active one without being painted for that.
    move.l a3,-[a7]
    st [ToolboxFlag].w
    bsr.w SelectWindow::KeepFlag
    Activated:
    move.l a3,-[a7]
    move.l d5,-[a7]
    Trap PaintOne
    move.l d6,-[a7]
    move.l a4,-[a7]
    move.l d6,-[a7]
    Trap UnionRgn
    move.l a3,-[a7]
    move.l d6,-[a7]
    Trap CalcVBehind
    move.l d5,-[a7]
    Trap DisposRgn
    move.l d6,-[a7]
    Trap DisposRgn
    bsr.w RestorePort
    movem.l [a7]+,d3-d6/a3-a4
    bra.w SizeWindow::DropTenBytes
.endproc

;; Calls a window's definition procedure, which is loaded first if it has been purged, and locked meanwhile.
;; In: a3 = the window (<WindowRecord>), d0 = one of <WindowMessage>, a word, d3 = the message's long
;; Out: d0 = the procedure's answer
;; Keeps: d3-d7, a2-a7
.proc CallWindow
    clr.l -[a7]
    moveq #0,d1
    move.b [WindowRecord::DEFINITION,a3],d1
    move.w d1,-[a7]
    move.l a3,-[a7]
    move.w d0,-[a7]
    move.l d3,-[a7]
    movea.l [WindowRecord::DEFINITION,a3],a0
    move.l [a0],d0
    bne Loaded

    ; The handle without the variation in its first byte.
    move.l a0,-[a7]
    clr.b [a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    move.l [a0],d0
    Loaded:
    bset #LOCKED_BIT,[a0]
    movea.l d0,a0
    jsr [a0]
    move.l [a7]+,d0
    movea.l [WindowRecord::DEFINITION,a3],a0
    bclr #LOCKED_BIT,[a0]
    rts
.endproc

;; Draws a window's frame.
;; In: a3 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc DrawWindowFrame
    movem.l d3,-[a7]
    moveq #0,d3
    moveq #WindowMessage::DRAW,d0
    bsr CallWindow
    move.l [a7]+,d3
    rts
.endproc

;; Has a window's definition procedure find what the window covers. A hidden window's regions are empty.
;; In: a3 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc FindRegions
    moveq #WindowMessage::REGIONS,d0
    tst.b [WindowRecord::VISIBLE,a3]
    .if SE_ROM
    beq Hidden

    ; The definition looks for the image's rectangle in the port, where a port with colors has something else: gives it
    ; that of the port's color image, a <BitMap> too, for the call.
    lea [DrawingPort::BITS + BitMap::BOUNDS,a3],a1
    move.l [a1]+,-[a7]
    move.l [a1]+,-[a7]
    tst.w [DrawingPort::BITS + BitMap::ROW_BYTES,a3]
    bpl CallIt
    movea.l [DrawingPort::BITS,a3],a0
    movea.l [a0],a0
    move.l [BitMap::BOUNDS + Rectangle::BOTTOM,a0],-[a1]
    move.l [BitMap::BOUNDS,a0],-[a1]
    CallIt:
    bsr CallWindow
    move.l [a7]+,[DrawingPort::BITS + BitMap::BOUNDS + Rectangle::BOTTOM,a3]
    move.l [a7]+,[DrawingPort::BITS + BitMap::BOUNDS,a3]
    rts
    Hidden:
    .else
    bne CallWindow
    .endif
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap SetEmptyRgn
    move.l [WindowRecord::CONTENT,a3],-[a7]
    Trap SetEmptyRgn
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    Trap SetEmptyRgn
    rts
.endproc

;; Draws a window's frame as the active window's or not: the HiliteWindow trap.
;; In: 4(a7) = whether it is, a word whose high byte is odd or 0, 6(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc HiliteWindow
    movem.l d3-d4/a3-a4,-[a7]
    movea.l [$0016,a7],a3
    move.b [$0014,a7],d3
    bsr.w UseScreenPort
    move.b [WindowRecord::HILITED,a3],d0
    eor.w d3,d0
    lsr.w #1,d0
    bcc Done
    move.b d3,[WindowRecord::HILITED,a3]
    bsr ClipToWindow
    bsr DrawWindowFrame
    Done:
    bsr.w RestorePort
    movem.l [a7]+,d3-d4/a3-a4
    bra.w DrawNew::DropSixBytes
.endproc

;; Has the Window Manager's port, which is in use, draw only where a window can be seen.
;; In: a3 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc ClipToWindow
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Clip:
    Trap SetClip
    move.l a3,-[a7]
    Trap ClipAbove
    rts
.endproc

;; Has the Window Manager's port, which is in use, draw only where the desktop is and no window in front of one.
;; In: a3 = the window (<WindowRecord>)
;; Keeps: d3-d7, a2-a7
.proc ClipToDesk
    move.l [GrayRgn].w,-[a7]
    bra ClipToWindow::Clip
.endproc

;; Changes a window's size: the SizeWindow trap. With a height and a width of 0 it does nothing.
;; In: 4(a7) = whether its program has to draw what is new, a word whose high byte isn't 0 if so, 6(a7) = the content's
;;   new height, a word, 8(a7) = its new width, a word, 10(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SizeWindow
    movem.l d3-d4/a3-a4,-[a7]
    move.l [$0016,a7],d3
    beq Done
    movea.l [$001A,a7],a3
    move.w [$0016,a7],d4
    lea [DrawingPort::RECTANGLE,a3],a4
    add.w [a4]+,d4
    add.w [a4]+,d3
    move.w d4,[a4]+
    move.w d3,[a4]+
    tst.b [WindowRecord::VISIBLE,a3]
    beq Done
    bsr.w UseScreenPort
    move.l a3,-[a7]
    Trap SaveOld
    move.b [$0014,a7],d3
    bsr Redraw
    Done:
    movem.l [a7]+,d3-d4/a3-a4
    DropTenBytes:
    movea.l [a7]+,a0
    adda.w #10,a7
    jmp [a0]
.endproc

;; Draws a window whose size or place has changed since <SaveOld>, and puts back the port that was in use.
;; In: a3 = the window (<WindowRecord>), d3 = whether its program has to draw what is new, a byte, d4 = the port
;; Keeps: d3-d7, a2-a7
.proc Redraw
    bsr.w FindRegions
    bsr ClipToWindow
    bsr.w DrawWindowFrame
    move.l a3,-[a7]
    move.b d3,-[a7]
    Trap DrawNew
    bsr.w RestorePort
    rts
.endproc

;; Gives a window the size and the place of one of <ZoomData>'s rectangles: the ZoomWindow trap. The port in use has to
;; be the window's.
;; In: 4(a7) = whether to make it the active one, a word whose high byte isn't 0 if so, 6(a7) = <WindowPart::ZOOM_IN> or
;;   <WindowPart::ZOOM_OUT>, a word, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc ZoomWindow
    movem.l d3-d6/a2-a4,-[a7]
    bsr.w UseScreenPort
    movea.l [$0024,a7],a3
    bsr.w FindRegions
    move.l a3,-[a7]
    Trap SaveOld
    movea.l [WindowRecord::DATA,a3],a2
    movea.l [a2],a2
    cmpi.w #WindowPart::ZOOM_IN,[7 * 4 + 6,a7]
    beq Rectangle
    addq.w #ZoomData::STANDARD,a2
    Rectangle:
    movea.l [WindowRecord::STRUCTURE,a3],a4
    move.l [a2]+,d0
    bsr.w OffsetWindow

    ; Its height and width.
    move.w [a2]+,d0
    move.w [a2]+,d1
    subq.w #Rectangle::RIGHT + 2,a2
    sub.w [a2]+,d0
    sub.w [a2]+,d1
    lea [DrawingPort::RECTANGLE,a3],a0
    add.w [a0]+,d0
    add.w [a0]+,d1
    move.w d0,[a0]+
    move.w d1,[a0]+
    moveq #1,d3
    bsr Redraw
    tst.b [$0020,a7]
    beq Activated
    move.l a3,-[a7]
    st [ToolboxFlag].w
    bsr.w SelectWindow::KeepFlag
    Activated:
    pea [DrawingPort::RECTANGLE,a3]
    Trap InvalRect
    movem.l [a7]+,d3-d6/a2-a4
    bra.w DropTwoLongs
.endproc

;; Follows the mouse in a window's close box while the button is held: the TrackGoAway trap. It goes on into <TrackBox>,
;; with the box as one more parameter.
;; In: 4(a7) = where the button was pressed, a point of the screen, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if the button was let go in the box
;; Keeps: d3-d7, a2-a6
.proc TrackGoAway
    movea.l [a7]+,a0
    move.w #WindowPart::CLOSE_BOX,-[a7]
    move.l a0,-[a7]
.endproc

;; Follows the mouse in a window's box while the button is held, and draws the box inverted while the mouse is in it:
;; the TrackBox trap.
;; In: 4(a7) = the box, a word, one of <WindowPart>, 6(a7) = where the button was pressed, a point of the screen, 10(a7)
;;   = the window (<WindowRecord>)
;; Out: a7 = without the parameters, (a7) = a Boolean, a word that the caller has made room for, with 1 in the high byte
;;   if the button was let go in the box
;; Keeps: d3-d7, a2-a6
.proc TrackBox
    link a6,#TrackBoxCall::LOCALS
    movem.l d3-d6/a3,-[a7]
    bsr.w UseScreenPort
    lea [TrackBoxCall::PART,a6],a0

    ; D6 is the box as a <WindowHit>, and D5 has it while it is drawn inverted.
    move.w [a0]+,d6
    subq.w #WindowPart::DRAG - WindowHit::DRAG,d6
    move.l [a0]+,[TrackBoxCall::MOUSE,a6]
    movea.l [a0]+,a3
    clr.w [a0]
    moveq #0,d5
    bsr.w ClipToWindow
    NextPlace:
    moveq #WindowMessage::HIT,d0
    move.l [TrackBoxCall::MOUSE,a6],d3
    bsr.w CallWindow
    cmp.w d6,d0
    beq Compare
    moveq #0,d0
    Compare:
    cmp.w d0,d5
    beq Drawn
    move.w d0,d5
    bsr InvertBox
    Drawn:
    pea [TrackBoxCall::MOUSE,a6]
    Trap GetMouse
    bsr.w CallDragHook
    clr.w -[a7]
    Trap WaitMouseUp
    tst.b [a7]+
    bne NextPlace
    tst.w d5
    beq Done
    addq.b #1,[TrackBoxCall::RESULT,a6]
    bsr InvertBox
    Done:
    bsr.w RestorePort
    movem.l [a7]+,d3-d6/a3
    unlk a6
    bra.w SizeWindow::DropTenBytes
.endproc

;; Draws a window's box the other way, inverted or not.
;; In: a3 = the window (<WindowRecord>), d6 = the box, a word, one of <WindowHit>
;; Out: d3 = the box, in the low word
;; Keeps: d4-d7, a2-a7
.proc InvertBox
    moveq #WindowMessage::DRAW,d0
    move.w d6,d3
    bsr.w CallWindow
    rts
.endproc

;; Brings a window to the front and makes it the active one: the SelectWindow trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc SelectWindow
    clr.b [ToolboxFlag].w

    ;; Does so with <ToolboxFlag> as it is.
    KeepFlag:
    subq.w #4,a7
    Trap FrontWindow
    move.l [8,a7],-[a7]
    bsr BringToFront::KeepFlag
    move.l [a7]+,d0
    beq Activate
    cmp.l [4,a7],d0
    beq Hilite
    bsr.w DeactivateWindow

    ;; Makes the front window the active one.
    ;; In: 4(a7) = the window (<WindowRecord>), or 0 if there is none
    ;; Out: a7 = without the parameter
    Activate:
    move.l [4,a7],d0
    move.l d0,[CurActivate].w
    beq Done
    Hilite:
    move.l d0,-[a7]
    st -[a7]
    Trap HiliteWindow
    Done:
    move.l [a7]+,[a7]
    rts
.endproc

;; Puts a window in front of all others: the BringToFront trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc BringToFront
    clr.b [ToolboxFlag].w

    ;; Does so with <ToolboxFlag> as it is.
    KeepFlag:
    movem.l d3-d6/a2-a4,-[a7]
    movea.l [$0020,a7],a3
    bsr.w UseScreenPort
    lea [WindowList].w,a2
    cmpa.l [a2],a3
    beq Done

    ; D3 collects what the windows in front of it cover, whose visible parts lose what this window covers.
    bsr.w PushRegion
    move.l [a7]+,d3
    movea.l [a2],a4
    NextWindow:
    cmpa.l a3,a4
    beq Collected
    tst.b [WindowRecord::VISIBLE,a4]
    beq NotShown
    .if SE_ROM
    movea.l a4,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],d6
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a4],d6
    .endif
    move.l [DrawingPort::VISIBLE,a4],d5
    move.l d5,-[a7]
    move.l d6,-[a7]
    bsr NegatePoint
    Trap OfsetRgn
    move.l d5,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l d5,-[a7]
    Trap DiffRgn
    move.l d5,-[a7]
    move.l d6,-[a7]
    Trap OfsetRgn
    move.l [WindowRecord::STRUCTURE,a4],-[a7]
    move.l d3,-[a7]
    move.l d3,-[a7]
    Trap UnionRgn
    NotShown:
    movea.l [WindowRecord::NEXT,a4],a4
    move.l a4,d0
    bne NextWindow
    Collected:
    move.l a3,-[a7]
    bsr.w UnlinkWindow
    move.l [a2],[WindowRecord::NEXT,a3]
    move.l a3,[a2]
    tst.b [ToolboxFlag].w
    bne Painted
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l d3,-[a7]
    move.l d3,-[a7]
    Trap SectRgn
    move.l a3,-[a7]
    move.l d3,-[a7]
    Trap PaintOne
    Painted:
    move.l a3,-[a7]
    Trap CalcVis
    move.l d3,-[a7]
    Trap DisposRgn
    Done:
    bsr.w RestorePort
    movem.l [a7]+,d3-d6/a2-a4
    move.l [a7]+,[a7]
    rts
.endproc

;; Changes the signs of a point's words, on the stack.
;; In: 4(a7) = the point, which stays there with the new signs
;; Keeps: d0-d7, a0-a7
.proc NegatePoint
    neg.w [4 + Point::DOWN,a7]
    neg.w [4 + Point::ACROSS,a7]
    rts
.endproc

;; Puts a window behind another: the SendBehind trap. If it was the front one, the next that is shown becomes the active
;; one.
;; In: 4(a7) = the window that it goes behind, or 0 for the last place, 8(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SendBehind
    movem.l d3-d4/a3,-[a7]
    movea.l [$0014,a7],a3
    bsr.w UseScreenPort
    subq.w #4,a7
    Trap FrontWindow
    cmpa.l [a7]+,a3
    bne Move
    movea.l a3,a0
    NextWindow:
    movea.l [WindowRecord::NEXT,a0],a0
    move.l a0,d0
    beq Move
    tst.b [WindowRecord::VISIBLE,a0]
    beq NextWindow
    move.l a0,-[a7]
    Trap SelectWindow
    Move:
    move.l a3,-[a7]
    bsr.w UnlinkWindow
    move.l [WindowRecord::STRUCTURE,a3],d3

    ; The windows from the one that was behind it on are drawn where it was.
    move.l [WindowRecord::NEXT,a3],-[a7]
    move.l [a7],-[a7]
    move.l a3,-[a7]
    move.l [$001C,a7],-[a7]
    bsr.w LinkWindow
    move.l d3,-[a7]
    Trap CalcVBehind
    move.l d3,-[a7]
    Trap PaintBehind
    bsr.w RestorePort
    movem.l [a7]+,d3-d4/a3
    bra.w DropTwoLongs
.endproc

;; Has a program draw only what has to be drawn again in a window: the BeginUpdate trap. The window's visible region
;; becomes its part in the update region, which is emptied, until <EndUpdate>.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc BeginUpdate
    movem.l d3-d4/a3,-[a7]
    movea.l [$0010,a7],a3
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],d3
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],d3
    .endif
    move.l [DrawingPort::VISIBLE,a3],d4

    ; The regions are put together in the screen's coordinates, which is also how <SaveVisRgn> keeps the visible one.
    move.l d4,-[a7]
    move.l d3,-[a7]
    bsr NegatePoint
    Trap OfsetRgn
    move.l d4,-[a7]
    move.l [SaveVisRgn].w,-[a7]
    Trap CopyRgn
    move.l d4,-[a7]
    move.l [WindowRecord::UPDATE,a3],-[a7]
    move.l d4,-[a7]
    Trap SectRgn
    move.l d4,-[a7]
    move.l d3,-[a7]
    Trap OfsetRgn
    move.l [WindowRecord::UPDATE,a3],-[a7]
    Trap SetEmptyRgn
    bra.w CloseWindow::Done
.endproc

;; Gives a window its visible region again after <BeginUpdate>: the EndUpdate trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc EndUpdate
    move.l a3,-[a7]
    movea.l [8,a7],a3

    ; The region's handle is pushed for all three calls.
    move.l [SaveVisRgn].w,-[a7]
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],-[a7]
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    .endif
    Trap OfsetRgn
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    Trap CopyRgn
    Trap SetEmptyRgn
    movea.l [a7]+,a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Finds the first window that is shown: the FrontWindow trap. <GhostWindow> doesn't count.
;; Out: (a7) = the window (<WindowRecord>), or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a7
.proc FrontWindow
    clr.l [4,a7]
    tst.b [NoWindows].w
    bne Done
    movea.l [WindowList].w,a0
    NextWindow:
    move.l a0,d0
    beq Found
    cmpa.l [GhostWindow].w,a0
    beq NotThis
    tst.b [WindowRecord::VISIBLE,a0]
    bne Found
    NotThis:
    movea.l [WindowRecord::NEXT,a0],a0
    bra NextWindow
    Found:
    move.l a0,[4,a7]
    Done:
    rts
.endproc

;; Drags a window's outline with the mouse while the button is held, and then moves the window there: the DragWindow
;; trap. It also becomes the active one, unless the Command key was held.
;; In: 4(a7) = the address of the rectangle that the mouse is kept in, 8(a7) = where the button was pressed, a point of
;;   the screen, 12(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc DragWindow
    link a6,#DragWindowCall::LOCALS
    movem.l d3-d6/a3-a4,-[a7]
    subq.w #2,a7
    Trap WaitMouseUp
    tst.b [a7]+
    beq.w Done

    ; The rectangle doesn't reach the menu bar, unless its top is less than 0.
    movea.l [DragWindowCall::BOUNDS,a6],a0
    move.w [a0]+,d0
    move.w [MBarHeight].w,d1
    addq.w #DRAG_MARGIN,d1
    cmp.w d1,d0
    .if SE_ROM
    bcc TopKnown
    .else
    bcc.w TopKnown
    .endif
    move.w d1,d0
    TopKnown:
    lea [DragWindowCall::LIMIT,a6],a1
    move.w d0,[a1]+
    move.w [a0]+,[a1]+
    move.l [a0],[a1]
    move.l [DragWindowCall::START,a6],d3
    movea.l [DragWindowCall::WINDOW,a6],a3
    bsr.w UseScreenPort
    move.l [GrayRgn].w,-[a7]
    Trap SetClip

    ; The Command key's bit is the sign of the seventh byte. With it, the outline goes behind the windows in front.
    pea [DragWindowCall::KEYS,a6]
    Trap GetKeys
    move.b [DragWindowCall::KEYS + 6,a6],d6
    bpl Clipped
    bsr.w ClipToDesk

    ; The new region's handle stays on the stack, as the room for the result.
    Clipped:
    bsr.w PushRegion
    movea.l [a7],a4
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l a4,-[a7]
    Trap CopyRgn
    move.l a4,-[a7]
    move.l d3,-[a7]
    pea [DragWindowCall::LIMIT,a6]
    move.l [a7],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    Trap DragGrayRgn
    move.l [a7]+,d5
    beq NotMoved
    cmpi.w #DRAGGED_AWAY,d5
    beq Dragged

    ; Where the content's top left goes: across, and then down.
    move.l a3,-[a7]
    move.l [DrawingPort::RECTANGLE,a3],d0
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    sub.w [BitMap::BOUNDS + Rectangle::LEFT,a0],d0
    .else
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    .endif
    add.w d5,d0
    move.w d0,-[a7]
    swap d0
    swap d5
    .if SE_ROM
    sub.w [BitMap::BOUNDS,a0],d0
    .else
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a3],d0
    .endif
    add.w d5,d0
    move.w d0,-[a7]
    tst.b d6
    spl -[a7]
    Trap MoveWindow
    Dragged:
    move.l a4,-[a7]
    Trap DisposRgn
    bsr.w RestorePort
    Done:
    movem.l [a7]+,d3-d6/a3-a4
    unlk a6
    bra.w GrowWindow::DropTwelveBytes
    NotMoved:
    tst.b d6
    bmi Dragged
    move.l a3,-[a7]
    Trap SelectWindow
    bra Dragged
.endproc

;; The pattern for an outline that is dragged: every other point.
GrayPattern:
    .byte $AA, $55, $AA, $55, $AA, $55, $AA, $55

;; Drags a region's outline with the mouse, in gray: the DragGrayRgn trap. It goes on into <DragTheRgn>, with its
;; parameters and results.
.proc DragGrayRgn
    move.l [GrayPattern,pc],[DragPattern].w
    move.l [GrayPattern + 4,pc],[DragPattern + 4].w
.endproc

;; Drags a region's outline with the mouse while the button is held, in the pattern of <DragPattern>: the DragTheRgn
;; trap. The region is changed to its outline, and moved with it.
;; In: 4(a7) = a routine to call meanwhile, or 0, 8(a7) = which way it goes, a word (<DragAxis>), 10(a7) = the address
;;   of the rectangle outside of which the outline isn't shown, 14(a7) = that of the one that the mouse's point is kept
;;   in, 18(a7) = where the button was pressed, a point, 22(a7) = the region's handle; all in the port's coordinates
;; Out: a7 = without the parameters, (a7) = how far it was dragged, down and then across, or <DRAGGED_AWAY> in both
;;   words if the button was let go outside of the rectangle at 10(a7), a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc DragTheRgn
    link a6,#DragCall::LOCALS
    movem.l d3-d5/a3,-[a7]
    lea [DragCall::START,a6],a0
    move.l [a0]+,d3
    movea.l [a0]+,a3
    clr.l [a0]
    pea [DragCall::PEN,a6]
    move.l [a7],-[a7]
    Trap GetPenState
    pea [DragPattern].w
    Trap PenPat
    move.w #DRAG_MODE,-[a7]
    Trap PenMode

    ; The region less itself with a smaller size is its outline.
    move.l a3,-[a7]
    bsr.w PushRegion
    move.l [a7],d4
    Trap CopyRgn
    move.l d4,-[a7]
    move.l [OneOne].w,-[a7]
    Trap InsetRgn
    move.l a3,-[a7]
    move.l d4,-[a7]
    move.l a3,-[a7]
    Trap DiffRgn
    move.l d4,-[a7]
    Trap DisposRgn
    move.l a3,-[a7]
    Trap PaintRgn

    ; D5 isn't 0 while the outline is on the screen, D3 is the mouse's last point, and D4 its new one.
    moveq #-1,d5
    NextPlace:
    subq.w #6,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.l [a7],d4
    move.l [DragCall::LIMIT,a6],-[a7]
    Trap PtInRect
    tst.b [a7]+
    beq.w OutsideLimit
    Move:
    move.l d4,d1
    swap d1
    cmp.l d4,d3
    beq Moved
    move.l d4,-[a7]
    sub.w d3,d4
    swap d3
    sub.w d3,d1
    move.w [DragCall::AXIS,a6],d0
    beq AxisKnown
    subq.w #DragAxis::ACROSS,d0
    bne OnlyDown
    clr.w d1
    bra AxisKnown
    OnlyDown:
    clr.w d4
    AxisKnown:
    add.w d1,[DragCall::RESULT + Point::DOWN,a6]
    add.w d4,[DragCall::RESULT + Point::ACROSS,a6]
    move.l a3,-[a7]
    move.w d4,-[a7]
    move.w d1,-[a7]
    tst.w d5

    ; Takes the outline away, and draws it at its new place.
    beq Erased
    move.l a3,-[a7]
    Trap PaintRgn
    Erased:
    Trap OfsetRgn
    move.l a3,-[a7]
    Trap PaintRgn
    moveq #-1,d5
    move.l [a7]+,d3
    Moved:
    move.l [DragCall::ACTION,a6],d0
    bsr CallDragHook::Call
    bsr CallDragHook
    move.l [Ticks].w,d0
    addq.l #DRAG_TICKS,d0
    Wait:
    cmp.l [Ticks].w,d0
    .if SE_ROM
    bhi Wait
    .else
    bne Wait
    .endif
    subq.w #2,a7
    Trap WaitMouseUp
    tst.b [a7]+
    bne NextPlace
    tst.w d5
    beq Released
    move.l a3,-[a7]
    Trap PaintRgn
    Released:
    Trap SetPenState
    subq.w #6,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.l [DragCall::SLOP,a6],-[a7]
    Trap PtInRect
    tst.b [a7]+
    bne Done
    move.l #DRAGGED_AWAY << 16 | DRAGGED_AWAY,[DragCall::RESULT,a6]
    Done:
    movem.l [a7]+,d3-d5/a3
    unlk a6
    movea.l [a7]+,a0
    adda.w #DragCall::RESULT - DragCall::ACTION,a7
    jmp [a0]
.endproc

;; Calls <DragHook>'s routine, if there is one.
.proc CallDragHook
    move.l [DragHook].w,d0

    ;; Calls a routine, if there is one.
    ;; In: d0 = its address, zero = set for none
    Call:
    beq Done
    movea.l d0,a0
    jsr [a0]
    Done:
    rts
.endproc

;; Goes on for <DragTheRgn> when the mouse isn't where the outline can be.
;; In: d4 = the mouse's point, d5 = whether the outline is on the screen, a word, a3 = the region, a6 = <DragCall>'s
;;   frame
;; Out: d4 = the point kept in <DragCall::LIMIT>'s rectangle if the outline was and is on the screen, d5 = whether it is
;;   on the screen now, a word
.proc OutsideLimit
    ; Outside of <DragCall::SLOP>'s rectangle, the outline disappears.
    subq.w #2,a7
    move.l d4,-[a7]
    move.l [DragCall::SLOP,a6],-[a7]
    Trap PtInRect
    tst.b [a7]+
    bne Near
    tst.w d5
    beq DragTheRgn::Moved
    moveq #0,d5
    Invert:
    move.l a3,-[a7]
    Trap PaintRgn
    bra DragTheRgn::Moved

    ; Inside of it, the outline is drawn again if it wasn't there, and otherwise the point stays at the edge of
    ; <DragCall::LIMIT>'s rectangle.
    Near:
    tst.w d5
    bne Pin
    moveq #1,d5
    bra Invert
    Pin:
    subq.w #4,a7
    move.l [DragCall::LIMIT,a6],-[a7]
    move.l d4,-[a7]
    Trap PinRect
    move.l [a7]+,d4
    bra.w DragTheRgn::Move
.endproc

;; Adds a region to what has to be drawn again in the window whose port is in use: the InvalRgn trap.
;; In: 4(a7) = the region's handle, in the window's coordinates
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc InvalRgn
    moveq #0,d0

    ;; Adds the region to the window's update region, or takes it out.
    ;; In: d0 = 0 to add it, or -1, a word
    ChangeUpdate:
    movem.l d3-d5/a3,-[a7]
    move.w d0,d5
    movea.l [a5],a0
    movea.l [a0],a3
    move.l [$0014,a7],d4
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],d3
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],d3
    .endif
    move.l d4,-[a7]
    move.l d3,-[a7]
    bsr.w NegatePoint
    Trap OfsetRgn
    move.l [WindowRecord::UPDATE,a3],-[a7]
    move.l d4,-[a7]
    move.l [WindowRecord::UPDATE,a3],-[a7]
    tst.w d5
    bne Subtract
    Trap UnionRgn
    bra Changed
    Subtract:
    Trap DiffRgn
    Changed:
    move.l d4,-[a7]
    move.l d3,-[a7]
    Trap OfsetRgn
    Done:
    movem.l [a7]+,d3-d5/a3
    move.l [a7]+,[a7]
    rts
.endproc

;; Adds a rectangle to what has to be drawn again in the window whose port is in use: the InvalRect trap.
;; In: 4(a7) = the rectangle's address, in the window's coordinates
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc InvalRect
    moveq #0,d0

    ;; Adds the rectangle to the window's update region, or takes it out.
    ;; In: d0 = 0 to add it, or -1, a word
    ChangeUpdate:
    movem.l d2-d5/a3,-[a7]
    move.w d0,d5

    ; The new region's handle takes the place of D2, which is pushed only for the room.
    Trap NewRgn
    move.l [a7],d4
    move.l [$0018,a7],-[a7]
    Trap RectRgn
    move.l d4,-[a7]
    move.w d5,d0
    bsr InvalRgn::ChangeUpdate
    move.l d4,-[a7]
    Trap DisposRgn
    bra InvalRgn::Done
.endproc

;; Takes a region out of what has to be drawn again in the window whose port is in use: the ValidRgn trap.
;; In: 4(a7) = the region's handle, in the window's coordinates
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc ValidRgn
    moveq #-1,d0
    bra InvalRgn::ChangeUpdate
.endproc

;; Takes a rectangle out of what has to be drawn again in the window whose port is in use: the ValidRect trap.
;; In: 4(a7) = the rectangle's address, in the window's coordinates
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc ValidRect
    moveq #-1,d0
    bra InvalRect::ChangeUpdate
.endproc

;; Follows the mouse with the outline of a window's new size while the button is held: the GrowWindow trap.
;; In: 4(a7) = the address of the sizes' limits (<GrowCall::LIMITS>), 8(a7) = where the button was pressed, a point of
;;   the screen, 12(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameters, (a7) = the new height and width, a word each, or 0 if they stay, a long that the
;;   caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GrowWindow
    link a6,#GrowCall::LOCALS
    movem.l d3-d7/a3-a4,-[a7]
    bsr.w UseScreenPort
    move.l [GrowCall::START,a6],d3
    movea.l [GrowCall::WINDOW,a6],a3
    bsr.w ClipToDesk
    pea [GrowCall::PEN,a6]
    move.l [a7],-[a7]
    Trap GetPenState
    Trap PenNormal
    move.w #DRAG_MODE,-[a7]
    Trap PenMode
    pea [GrayPattern,pc]
    Trap PenPat
    lea [GrowCall::OUTLINE,a6],a4
    move.l [DrawingPort::RECTANGLE,a3],[a4]
    move.l [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],[Rectangle::BOTTOM,a4]
    move.l a4,-[a7]
    .if SE_ROM
    movea.l a3,a0
    bsr.w GetPortImage
    move.l [BitMap::BOUNDS,a0],-[a7]
    .else
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    .endif
    bsr.w NegatePoint
    Trap OffsetRect
    bsr InvertOutline

    ; D6 is the size as it was, and D5 how far the mouse is from the content's bottom right.
    bsr.w OutlineSize
    move.l d0,d6
    subq.w #4,a7
    move.l d3,-[a7]
    move.l [Rectangle::BOTTOM,a4],-[a7]
    bsr.w DeltaPoint
    move.l [a7]+,d5
    NextPlace:
    move.l d3,-[a7]
    bsr FindGrowPlace
    move.l [a7],d0
    move.l d3,-[a7]
    move.l d0,-[a7]
    bsr.w DeltaPoint
    move.l [a7]+,d7
    beq Drawn

    ; Takes the outline away, and draws the new one.
    bsr InvertOutline
    add.w d7,[Rectangle::RIGHT,a4]
    swap d7
    add.w d7,[Rectangle::BOTTOM,a4]
    bsr InvertOutline
    Drawn:
    bsr.w CallDragHook
    clr.w -[a7]
    Trap WaitMouseUp
    tst.b [a7]+
    bne NextPlace
    bsr InvertOutline
    bsr OutlineSize
    cmp.l d0,d6
    bne Changed
    moveq #0,d0
    Changed:
    move.l d0,[GrowCall::RESULT,a6]
    Trap SetPenState
    bsr.w RestorePort
    movem.l [a7]+,d3-d7/a3-a4
    unlk a6
    DropTwelveBytes:
    movea.l [a7]+,a0
    adda.w #12,a7
    jmp [a0]
.endproc

;; Draws the outline of a window's new size, or takes it away.
;; In: a3 = the window (<WindowRecord>), a4 = the content's rectangle, in the screen's coordinates
;; Keeps: d3-d7, a2-a7
.proc InvertOutline
    move.l d3,-[a7]
    moveq #WindowMessage::GROW,d0
    move.l a4,d3
    bsr.w CallWindow
    move.l [a7]+,d3
    rts
.endproc

;; Finds the mouse's point, or the nearest that gives the window a size it may have.
;; In: a4 = the content's rectangle, d5 = how far the mouse is from its bottom right, down and then across, a6 =
;;   <GrowCall>'s frame
;; Out: d3 = the point, d5 = as before
;; Keeps: d4-d7, a2-a7
.proc FindGrowPlace
    ; The rectangle's bottom right is changed for a moment to find the size.
    move.l [Rectangle::BOTTOM,a4],-[a7]
    subq.w #8,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.l d5,-[a7]
    bsr.w DeltaPoint
    move.l [a7]+,[Rectangle::BOTTOM,a4]
    bsr OutlineSize
    move.l [a7],[Rectangle::BOTTOM,a4]

    ; The room for the result is where that was kept.
    move.l [GrowCall::LIMITS,a6],-[a7]
    move.l d0,-[a7]

    ; The top left, the size and the mouse's distance make the point.
    Trap PinRect
    swap d5
    move.w [a4],d3
    add.w [a7]+,d3
    add.w d5,d3
    swap d3
    swap d5
    move.w [Rectangle::LEFT,a4],d3
    add.w [a7]+,d3
    add.w d5,d3
    rts
.endproc

;; Finds a rectangle's height and width.
;; In: a4 = the rectangle
;; Out: d0 = the height in the high word and the width in the low one
;; Keeps: d1-d7, a1-a7
.proc OutlineSize
    subq.w #4,a7
    move.l [Rectangle::BOTTOM,a4],-[a7]
    move.l [a4],-[a7]
    bsr.w DeltaPoint
    move.l [a7]+,d0
    rts
.endproc

;; Finds which part of which window a point is in: the FindWindow trap.
;; In: 4(a7) = where to put the window, 0 for none, 8(a7) = the point, on the screen
;; Out: a7 = without the parameters, (a7) = the part, one of <WindowPart>, a word that the caller has made room for
;; Keeps: d1, d3-d7, a2-a6
.proc FindWindow
    movem.l d1/d3/a3,-[a7]
    lea [$0010,a7],a0
    movea.l [a0]+,a1
    clr.l [a1]
    move.l [a0]+,d3
    clr.w [a0]
    moveq #0,d1
    move.w [MBarHeight].w,d1
    swap d1

    ; The whole point is compared, but only the line matters.
    cmp.l d1,d3
    bge NotMenuBar
    moveq #WindowPart::MENU_BAR,d0
    bra Answer
    NotMenuBar:
    movea.l [WindowList].w,a3
    NextWindow:
    move.l a3,d0
    beq Desk
    tst.b [WindowRecord::VISIBLE,a3]
    beq NotHere
    clr.w -[a7]
    move.l d3,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap PtInRgn
    tst.b [a7]+
    beq NotHere
    moveq #WindowMessage::HIT,d0
    bsr.w CallWindow
    tst.w d0
    bne Found
    NotHere:
    movea.l [WindowRecord::NEXT,a3],a3
    bra NextWindow
    Found:
    movea.l [$0010,a7],a0
    move.l a3,[a0]
    tst.w [WindowRecord::KIND,a3]
    bpl ProgramWindow
    moveq #WindowPart::DESK_ACCESSORY,d0
    Answer:
    bra Done
    ProgramWindow:
    cmpi.w #WindowHit::DRAG,d0
    blt Content
    bgt OtherBox
    moveq #WindowPart::DRAG,d0
    bra Done
    OtherBox:
    addq.w #WindowPart::DRAG - WindowHit::DRAG,d0
    bra Done
    Content:
    moveq #WindowPart::CONTENT,d0
    Done:
    move.w d0,[$0018,a7]
    movem.l [a7]+,d1/d3/a3
    bra.w DropTwoLongs

    ; With a routine that draws the desktop, a click there is a desk accessory's.
    Desk:
    move.l [DeskHook].w,d0
    beq Done
    moveq #WindowPart::DESK_ACCESSORY,d0
    bra Done
.endproc

;; Draws a window's size box: the DrawGrowIcon trap.
;; In: 4(a7) = the window (<WindowRecord>)
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DrawGrowIcon
    movem.l d4/a3,-[a7]
    movea.l [$000C,a7],a3
    bsr.w UseScreenPort
    moveq #WindowMessage::SIZE_BOX,d0
    bsr.w CallWindow
    bsr.w RestorePort
    movem.l [a7]+,d4/a3
    move.l [a7]+,[a7]
    rts
.endproc
