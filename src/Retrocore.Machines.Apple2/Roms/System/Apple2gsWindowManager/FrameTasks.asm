; retrocore: style=strict
;; What the definition procedure of windows does for <TaskMaster>, and the routine for the arrows of the scroll bars.

;; <FRAME_CALL_TASK>: does what the user's click in a part of the window is for. The word after the call's long word is
;; the part, as <FindWindow> gives it.
;; In: A = the low word of the pointer to the task record, X = its high word
;; Out: A = the part for the program to handle, or 0, X = for 0 what was done
.proc DoTask
    ;; The pointer to the task record.
    Task = $15

    ;; The pointer to the call's parameters.
    Parameters = $40

    sta Task
    stx Task + 2
    ldy #CALL_PARAMETERS_MORE
    lda [Parameters],y
    sec
    sbc #FOUND_CONTENT
    bcc Unknown
    cmp #9
    bcc HasIndex

    ;; It isn't a part of a window.
    Unknown:
    lda #(FOUND_SPECIAL - FOUND_CONTENT)

    ;; A has the part from 0 on.
    HasIndex:
    asl a
    tax
    jmp (PartTasks,x)
.endproc

;; The routines for the parts from <FOUND_CONTENT> on.
PartTasks:
    .word ClickContent
    .word DragByUser
    .word ClickSizeBox
    .word ClickClose
    .word ClickZoom
    .word ClickInfo
    .word ClickInfo::GivePart
    .word ClickInfo::GivePart
    .word ClickFrame

;; A click in the information bar: the program handles it. In a window that isn't active, it makes that active, unless
;; the task mask has <TASK_INFO>.
.proc ClickInfo
    ldy #TASK_MASK
    lda [DoTask::Task],y
    and #TASK_INFO
    beq IsForWindow
    ldx #0
    lda #FOUND_INFO
    rts

    ;; The mask doesn't have it.
    IsForWindow:
    jsr MakeActive
    bcc GivePart
    ldx #FOUND_INFO
    lda #0
    rts

    ;; The part is for the program. Two other parts and the content's routine come here too.
    GivePart:
    ldy #CALL_PARAMETERS_MORE
    lda [DoTask::Parameters],y
    ldx #0
    rts
.endproc

;; A click in the title bar: has the user drag the window.
.proc DragByUser
    ldy #TASK_MASK
    lda [DoTask::Task],y
    and #TASK_DRAG
    bne IsForWindow
    ldx #0
    lda #FOUND_DRAG
    rts

    ;; The mask has the bit. Can the user drag the window?
    IsForWindow:
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_CAN_MOVE
    beq Done

    ; A place that nothing uses is made one of the screen. The other clicks do this too.
    jsr MakeGlobal
    ldx #0
    ldy #TASK_MODIFIERS
    lda [DoTask::Task],y
    and #EVENT_APPLE_KEY
    bne HasFlag
    ldx #$8000

    ;; X has bit 15 to have the window be active then, which it doesn't with the Apple key.
    HasFlag:
    phx
    jsr PushMouse
    pea 8
    pea 0
    pea 0
    jsr PushClickedWindow
    ldx #TOOL_DRAG_WINDOW
    jsl ToolDispatcher

    ;; It was dragged, or can't be.
    Done:
    ldx #FOUND_DRAG
    lda #0
    rts
.endproc

;; A click in the content: makes the window active, if it isn't. If it was, or the frame has <FRAME_QUICK_CONTENT>,
;; the program gets the click too.
.proc ClickContent
    ldy #TASK_MASK
    lda [DoTask::Task],y
    and #TASK_CONTENT
    beq Done
    jsr MakeActive
    bcc ClickInfo::GivePart
    ldy #WINDOW_FRAME
    lda [WindowDefinition::ItsWindow],y
    and #FRAME_QUICK_CONTENT
    bne ClickInfo::GivePart

    ;; It was only for that.
    Done:
    ldx #FOUND_CONTENT
    lda #0
    rts
.endproc

;; A click in the close box: follows the mouse. The program closes the window, if the button was released there.
.proc ClickClose
    jsr MakeGlobal
    pha
    jsr PushMouse
    jsr PushClickedWindow
    ldx #TOOL_TRACK_GO_AWAY
    jsl ToolDispatcher
    pla
    bne Close
    ldx #FOUND_CLOSE
    lda #0
    rts

    ;; It was.
    Close:
    ldx #0
    lda #FOUND_CLOSE
    rts
.endproc

;; A click in the zoom box: follows the mouse, and zooms the window.
.proc ClickZoom
    jsr MakeGlobal
    pha
    jsr PushMouse
    jsr PushClickedWindow
    ldx #TOOL_TRACK_ZOOM
    jsl ToolDispatcher
    ldx #FOUND_TRACKED_ZOOM
    pla
    beq Done
    jsr PushClickedWindow
    ldx #TOOL_ZOOM_WINDOW
    jsl ToolDispatcher
    ldx #FOUND_ZOOM

    ;; X has what was done.
    Done:
    lda #0
    rts
.endproc

;; A click in the size box: has the user drag the window's size, if the window was active.
.proc ClickSizeBox
    jsr MakeActive
    bcc IsActive
    lda #0
    tax
    rts

    ;; It was. The content has at least a width of 100 and a height of 40.
    IsActive:
    jsr MakeGlobal
    pha
    pha
    pea 100
    pea 40
    jsr PushMouse
    jsr PushClickedWindow
    ldx #TOOL_GROW_WINDOW
    jsl ToolDispatcher
    jsr PushClickedWindow
    ldx #TOOL_SIZE_WINDOW
    jsl ToolDispatcher
    ldx #FOUND_GROW
    lda #0
    rts
.endproc

;; A click in another part of the frame: has the scroll bars scroll, if the window was active.
.proc ClickFrame
    ;; The handle of the control at the mouse's place.
    FoundControl = $19

    ;; Its high word.
    FoundHigh = $1B

    jsr MakeActive
    bcs Done
    jsr StartFrame
    jsr MakeGlobal
    pha
    lda #FoundControl
    jsr PushVariable & $FFFF
    jsr PushMouse
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    beq NoBar
    pha
    pha
    pei (FoundHigh)
    pei (FoundControl)
    ldx #TOOL_GET_CTL_REF_CON
    jsl ToolDispatcher
    pla
    pla
    cmp #FRAME_KIND_BOTTOM_BAR
    beq ScrollBar
    cmp #FRAME_KIND_RIGHT_BAR
    beq ScrollBar

    ;; It isn't in a scroll bar.
    NoBar:
    jsr EndFrameCall

    ;; Something else was done.
    Done:
    ldx #FOUND_FRAME_CONTROL
    lda #0
    rts

    ;; Follows the mouse in the scroll bar.
    ScrollBar:
    pha
    jsr PushMouse
    pea FIRMWARE_BANK >> 16
    pea ScrollAction & $FFFF
    pei (FoundHigh)
    pei (FoundControl)
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    jsr EndFrameCall
    ldx #FOUND_FRAME
    lda #0
    rts
.endproc

;; Has the window of the click be the active one, if it isn't the first.
;; Out: carry = clear if it was the first
.proc MakeActive
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    ldy #TASK_DATA
    cmp [DoTask::Task],y
    bne IsBehind
    txa
    iny
    iny
    cmp [DoTask::Task],y
    bne IsBehind
    clc
    rts

    ;; It wasn't.
    IsBehind:
    jsr PushClickedWindow
    ldx #TOOL_SELECT_WINDOW
    jsl ToolDispatcher
    sec
    rts
.endproc

;; Pushes the pointer to the window of the click, under the return address.
.proc PushClickedWindow
    ldy #TASK_DATA + 2
    bra PushMouse::PushLong
.endproc

;; Pushes the mouse's place, under the return address.
.proc PushMouse
    ldy #TASK_COLUMN

    ;; Pushes the long word whose high word is at the place Y of the task record.
    PushLong:
    plx
    lda [DoTask::Task],y
    pha
    dey
    dey
    lda [DoTask::Task],y
    pha
    phx
    rts
.endproc

;; Makes a place in two words that nothing uses one of the screen.
.proc MakeGlobal
    ;; The place.
    UnusedPlace = $1F

    lda #UnusedPlace
    jsr PushVariable & $FFFF
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    rts
.endproc

;; Has drawing go to the window's frame.
.proc StartFrame
    ;; The pointer to the window's record: its low word.
    RecordLow = $44

    ;; Its high word.
    RecordHigh = $46

    pei (RecordHigh)
    pei (RecordLow)
    ldx #TOOL_START_FRAME_DRAWING
    jsl ToolDispatcher
    rts
.endproc

;; Has it not go there any more.
.proc EndFrameCall
    ldx #TOOL_END_FRAME_DRAWING
    jsl ToolDispatcher
    rts
.endproc

;; The action procedure of the scroll bars: <TrackControl> calls it again and again while the button is down in an
;; arrow or a page, and once after the thumb was dragged. The direct page is that of the definition procedure's
;; variables.
.proc ScrollAction
    ;; The control's handle: its low word.
    HandleLow = $04

    ;; Its high word.
    HandleHigh = $06

    ;; The part. Bit 7 is set for the thumb.
    Part = $08

    ;; The control's handle, and then the pointer to its record.
    Bar = $15

    ;; How far an arrow scrolls.
    ArrowStep = $19

    ;; How far a page scrolls.
    PageStep = $1B

    lda HandleHigh,s
    tax
    lda HandleLow,s
    jsr LoadActionBar::LoadIt
    ldx #WINDOW_SCROLL_LINES
    ldy #CONTROL_FLAGS
    lda [Bar],y
    and #SCROLL_HORIZONTAL
    beq HasDirection
    ldx #WINDOW_SCROLL_COLUMNS

    ;; X has the place of the step for the bar's direction.
    HasDirection:
    txy
    lda [WindowDefinition::ItsWindow],y
    sta ArrowStep

    ; A page follows the arrow's step for the same direction.
    iny
    iny
    iny
    iny
    lda [WindowDefinition::ItsWindow],y
    bne HasPage
    ldx #CONTROL_RECTANGLE + 4
    ldy #CONTROL_FLAGS
    lda [Bar],y
    and #SCROLL_HORIZONTAL
    beq HasEnd
    inx
    inx

    ;; A page of 0 is for the size of the bar, less 10.
    HasEnd:
    txy
    lda [Bar],y
    dey
    dey
    dey
    dey
    sec
    sbc [Bar],y
    sbc #10

    ;; A has the page.
    HasPage:
    sta PageStep
    lda Part,s
    and #$007F
    bne HasPart
    brl ScrollBarTo::EndAction

    ;; The mouse is in the bar.
    HasPart:
    asl a
    tax
    ldy #CONTROL_VALUE
    jmp (ScrollParts - 2,x)
.endproc

;; The routines for the parts from 1 on: the thumb, three that do nothing, and the arrows and the pages.
ScrollParts:
    .word ScrollBarTo
    .word ScrollBarTo::EndAction
    .word ScrollBarTo::EndAction
    .word ScrollBarTo::EndAction
    .word ScrollBarTo::ArrowUp
    .word ScrollBarTo::ArrowDown
    .word ScrollBarTo::PageUp
    .word ScrollBarTo::PageDown

;; Scrolls for a part of the bar: the thumb, whose place the control's value has, comes in at the start, and the
;; others further down.
.proc ScrollBarTo
    ;; The bar's new value.
    NewValue = $01

    ;; Each half of the control's handle, as it is pushed.
    HandlePart = $08

    ;; The part, in the high byte.
    PartBelow = $09

    ;; How many columns the content moves.
    ColumnChange = $1D

    ;; How many lines.
    LineChange = $1F

    ; The bar has the value from before again until the content is there.
    lda [ScrollAction::Bar],y
    tax
    pha
    ldy #FRAME_CONTROL_KNOWN_VALUE
    lda [ScrollAction::Bar],y
    ldy #CONTROL_VALUE
    sta [ScrollAction::Bar],y
    ldy #FRAME_CONTROL_KNOWN_VALUE
    txa
    sta [ScrollAction::Bar],y
    bra HasValue

    ;; The arrow up or left.
    ArrowUp:
    lda [ScrollAction::Bar],y
    sec
    sbc ScrollAction::ArrowStep
    bra CheckLeast

    ;; The arrow down or right.
    ArrowDown:
    lda ScrollAction::ArrowStep
    bra CheckMost

    ;; The page before.
    PageUp:
    lda [ScrollAction::Bar],y
    sec
    sbc ScrollAction::PageStep

    ;; The value isn't less than 0.
    CheckLeast:
    pha
    bcs HasValue
    lda #0
    bra Limit

    ;; The page after.
    PageDown:
    lda ScrollAction::PageStep

    ;; It isn't more than what is left of the data.
    CheckMost:
    clc
    adc [ScrollAction::Bar],y
    pha
    ldy #FRAME_CONTROL_TOTAL
    lda [ScrollAction::Bar],y
    dey
    dey
    sec
    sbc [ScrollAction::Bar],y
    cmp NewValue,s
    bcs HasValue

    ;; A has the limit.
    Limit:
    sta NewValue,s

    ;; The value is on the stack.
    HasValue:
    ldy #CONTROL_FLAGS
    lda [ScrollAction::Bar],y
    and #SCROLL_HORIZONTAL
    beq FindChange
    ldy #WINDOW_ORIGIN_MASK
    pla
    and [WindowDefinition::ItsWindow],y
    pha

    ;; How far does the content move, and in which direction?
    FindChange:
    ldy #CONTROL_VALUE
    lda [ScrollAction::Bar],y
    sec
    sbc NewValue,s
    tax
    ldy #CONTROL_FLAGS
    lda [ScrollAction::Bar],y
    ldy #0
    and #SCROLL_HORIZONTAL
    beq HasChange
    tya
    txy
    tax

    ;; X has the lines, and Y the columns.
    HasChange:
    sty ColumnChange
    stx LineChange
    ldy #WINDOW_ORIGIN_LINE
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc LineChange
    pha
    ldy #WINDOW_ORIGIN_COLUMN
    lda [WindowDefinition::ItsWindow],y
    sec
    sbc ColumnChange
    bpl Scroll
    lda #0

    ;; Scrolls the content, and has the bar show it.
    Scroll:
    tax
    pla
    jsr ScrollContent
    jsr LoadActionBar
    ldy #FRAME_CONTROL_KNOWN_VALUE
    lda [ScrollAction::Bar],y
    tax
    lda NewValue,s
    sta [ScrollAction::Bar],y
    lda PartBelow,s
    bpl SetValue
    txa
    ldy #CONTROL_VALUE
    sta [ScrollAction::Bar],y

    ;; Sets the bar's value.
    SetValue:
    lda HandlePart,s
    pha
    lda HandlePart,s
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Parts that don't scroll come here too.
    EndAction:
    ; Moves the return address over the parameters.
    lda 0,s
    sta 6,s
    lda 2,s
    sta 8,s
    pla
    pla
    pla
    rtl
.endproc

;; Loads the pointer to the control's record.
.proc LoadActionBar
    ;; The control's handle, below a value and the return address: its low word.
    HandleLowBelow = $08

    ;; Its high word.
    HandleHighBelow = $0A

    lda HandleHighBelow,s
    tax
    lda HandleLowBelow,s

    ;; A and X have the handle.
    LoadIt:
    sta ScrollAction::Bar
    stx ScrollAction::Bar + 2
    ldy #2
    lda [ScrollAction::Bar],y
    tay
    lda [ScrollAction::Bar]
    sta ScrollAction::Bar
    sty ScrollAction::Bar + 2
    rts
.endproc
